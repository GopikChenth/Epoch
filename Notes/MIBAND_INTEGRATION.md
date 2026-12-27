# Mi Band Auto-Tracking Integration Guide

Guide for reading workout stats from a **Xiaomi Smart Band (Mi Band)** into **Forge** to auto-complete gym habits and optionally store session metrics. Covers both **Forge v1** (current React Native / Expo SDK 54 repo) and **Forge 2.0** (the Flutter + Drift + Kotlin/Pigeon architecture in [ARCHITECTURE_UPGRADE.md](ARCHITECTURE_UPGRADE.md)).

---

## 1. Scope & Reality Check

What a Mi Band reliably provides vs. what it does **not**:

| Available from Mi Band | Not reliably available |
| --- | --- |
| Workout type (e.g., Strength Training, Freestyle, Running) | Exercise names (e.g., Bench Press vs. Squat) |
| Start / end timestamps & duration | Weights, sets, reps, RPE |
| Heart rate samples (avg / max / timeline) | True progressive overload / 1RM data |
| Calories burned & step count | Rest timer events per set |

**Practical fit for Forge:**
- **Auto-complete the Gym habit** when a qualifying workout session is detected on a local date.
- **Attach session summaries** (duration, calories, avg/max HR, source app) to the workout log in Forge 2.0 — while keeping sets, reps, weights, and PRs manually logged in Forge.

---

## 2. Approach Comparison

```mermaid
flowchart LR
    B["Mi Band"] -->|"BLE (encrypted)"| C["Mi Fitness / Zepp Life / Notify / Gadgetbridge"]
    C -->|"Writes ExerciseSession"| HC["Android Health Connect"]
    HC -->|"readRecords()"| F["Forge App"]
    B -.->|"Hard: 16-byte auth key + protobuf"| D["Direct BLE in Forge"]
```

| Approach | Effort | Reliability | Best For |
| --- | --- | --- | --- |
| **1. Android Health Connect** *(Recommended)* | Low–Medium | High (with bridge caveat below) | Auto-completing Gym habit + reading duration, HR, calories |
| **2. Direct BLE in Forge** | Very High | Low–Medium | Fully standalone app with no companion app |
| **3. Reverse-Engineering (REA) Mi Fitness** | High | Case-specific | Inspecting unsupported workout formats on newer bands |

> **Recommendation:** Start with **Health Connect**. Only consider direct BLE or APK reverse-engineering if you hit a specific gap that neither Mi Fitness, *Notify for Xiaomi*, nor *Gadgetbridge* covers.

---

## 3. Mi Band Model & Companion App Matrix

| Generation | Official App | Protocol | Notes |
| --- | --- | --- | --- |
| **Mi Band 1–7** | Zepp Life (formerly Mi Fit) | Huami BLE (older, well-documented) | Zepp Life Health Connect/Google Fit sync is generally steadier than Mi Fitness. |
| **Mi Band 8 / 9 / 10** | Mi Fitness (`com.xiaomi.wearable`) | Xiaomi **protobuf over encrypted BLE** | Requires a **16-byte auth key** for third-party BLE tools (Gadgetbridge, Notify, custom clients). |

### Known Health Connect Sync Caveats (Mi Fitness)
- Official **Mi Fitness** frequently drops or delays specific workout types (especially **Strength Training** / custom workouts) when pushing `ExerciseSession` records to Health Connect.
- Aggressive Android battery management stops Mi Fitness background sync.

**Mitigations:**
1. In Android **Settings → Apps → Mi Fitness → Battery**, set usage to **Unrestricted**.
2. Open **Mi Fitness → Profile → Third-party data / Data Sharing → Health Connect** and confirm **Exercise**, **Heart rate**, and **Calories** read/write permissions are enabled.
3. Pull down inside Mi Fitness to force a band sync before debugging missing records.
4. If official sync remains unreliable, use a bridge app that writes more consistently to Health Connect:
   - **Notify for Xiaomi & Mi Fitness** (paid/freemium Play Store app)
   - **Gadgetbridge** (open source; requires extracting the 16-byte auth key once)

---

## 4. Path A — Forge v1 (Current React Native / Expo SDK 54)

Current repo baseline ([package.json](../package.json), [app.json](../app.json)):
- Expo SDK `~54.0.31`, React Native `0.81.5`, `newArchEnabled: true`
- `expo-dev-client` installed with a native [android/](../android/) project (**Expo Go is not supported** for Health Connect; use a dev build via `npx expo run:android` or EAS Build)
- Zustand + MMKV local persistence in [src/context/habitStore.js](../src/context/habitStore.js)

### 4.1 Dependencies & Config

Install **`react-native-health-connect`** (v4+) and **`expo-build-properties`**. Do **not** install `expo-health-connect` — it is deprecated and merged into `react-native-health-connect` (installing both causes duplicate native class build errors).

```bash
npm install react-native-health-connect
npm install expo-build-properties --save-dev
```

Update plugins in [app.json](../app.json):

```json
{
  "expo": {
    "plugins": [
      "expo-font",
      [
        "react-native-health-connect",
        {
          "isBackgroundPermissionGranted": false
        }
      ],
      [
        "expo-build-properties",
        {
          "android": {
            "minSdkVersion": 26,
            "compileSdkVersion": 35,
            "targetSdkVersion": 35
          }
        }
      ]
    ]
  }
}
```

Rebuild the native Android project after config changes:

```bash
npx expo prebuild --platform android
npx expo run:android
```

> **Note:** On **Android 14+**, Health Connect is built into the OS. On **Android 8–13 (API 26–33)**, it must be installed from the Google Play Store. Handle `getSdkStatus()` gracefully in UI.
> **Play Store note:** Publishing an app that requests Health Connect permissions requires declaring usage in Google Play Console and providing a privacy-policy rationale screen. For personal sideloaded APKs, only the runtime permission prompt and Android manifest intent are needed.

### 4.2 Permissions to Request

Start read-only and foreground-only (sync on app open / manual refresh — avoids requesting background Health Connect permission until truly needed):

```javascript
import { initialize, requestPermission } from "react-native-health-connect";

export async function connectHealthConnect() {
  const ready = await initialize();
  if (!ready) return false;

  const granted = await requestPermission([
    { accessType: "read", recordType: "ExerciseSession" },
    // Optional: only request if displaying workout summaries
    { accessType: "read", recordType: "HeartRate" },
    { accessType: "read", recordType: "TotalCaloriesBurned" },
  ]);

  return granted.some(
    (p) => p.accessType === "read" && p.recordType === "ExerciseSession"
  );
}
```

### 4.3 Reading Workouts & Correlating Metrics

`ExerciseSession` is only the time window. Heart rate and calories are stored as **separate record types** and must be queried using the session's `startTime` and `endTime`:

```javascript
import { readRecords } from "react-native-health-connect";

export async function fetchRecentWorkouts(sinceIso) {
  const { records: sessions } = await readRecords("ExerciseSession", {
    timeRangeFilter: {
      operator: "between",
      startTime: sinceIso,
      endTime: new Date().toISOString(),
    },
  });

  // Optionally correlate HR & calories for each session
  return Promise.all(
    sessions.map(async (session) => {
      const range = {
        operator: "between",
        startTime: session.startTime,
        endTime: session.endTime,
      };
      const [{ records: hr }, { records: calories }] = await Promise.all([
        readRecords("HeartRate", { timeRangeFilter: range }),
        readRecords("TotalCaloriesBurned", { timeRangeFilter: range }),
      ]);

      return {
        externalId: session.metadata?.id ?? `${session.startTime}_${session.endTime}`,
        origin: session.metadata?.dataOrigin ?? "unknown",
        exerciseType: session.exerciseType,
        title: session.title ?? "",
        startTime: session.startTime,
        endTime: session.endTime,
        heartRateRecords: hr,
        calorieRecords: calories,
      };
    })
  );
}
```

### 4.4 Mapping to Forge v1's Habit Store

Important rules when integrating with [src/context/habitStore.js](../src/context/habitStore.js):

1. **Idempotent completion (critical):**
   `toggleHabit(id)` and `toggleDateForHabit(id, dateStr)` *toggle* state — calling them twice would un-complete the habit. Either:
   - Check `!habit.completedDates.includes(localDate)` before calling `toggleDateForHabit`, **or**
   - Add a dedicated idempotent action (e.g., `markHabitCompletedForDate(id, dateStr)`) that skips if already completed and preserves existing streak/gem milestone logic.
2. **Respect `activeWeekdays`:**
   `toggleDateForHabit` already skips unscheduled dates when not previously completed. Keep the same behavior (or allow a user setting to decide whether rest-day workouts count).
3. **Convert UTC → local `YYYY-MM-DD`:**
   Health Connect timestamps are UTC ISO-8601 strings; Forge indexes `completedDates` using local `YYYY-MM-DD` (`formatLocalDate(new Date(session.startTime))`). Always convert using local time so late-evening / early-morning workouts land on the right day.
4. **Filter & deduplicate:**
   - Filter by qualifying `exerciseType` (prefer library enum constants over hardcoded integers, e.g., strength training / weightlifting / other workout) and a minimum duration threshold (e.g., `>= 10 min` to ignore accidental wrist taps).
   - Optionally filter by `metadata.dataOrigin` (e.g., `com.xiaomi.wearable` for Mi Fitness).
   - Persist a `syncedWorkoutIds` set (and `targetGymHabitId` + `lastSyncedAt`) in MMKV so repeated syncs never re-process old records or override a user manually unchecking a day.
5. **Sync triggers:**
   - On app foreground (`AppState` change to `"active"`)
   - Manual **"Sync now"** button in Settings (also show last sync time and SDK/permission status)
   - Look back **7 days** (or since `lastSyncedAt - 1 day`) to catch workouts synced late from the band.

### 4.5 Suggested Settings UI (Forge v1)

Keep settings minimal in [src/pages/settings.jsx](../src/pages/settings.jsx):
- Toggle: **Auto-track Gym from Health Connect**
- Picker: **Linked Gym Habit** (from `habits`)
- Control: **Minimum workout duration** (default `10–15 min`)
- Button: **Sync now** + status text (e.g., `Last synced: 2m ago · 1 workout imported`)

---

## 5. Path B — Forge 2.0 (Flutter + Drift + Kotlin/Pigeon)

Follow the thin-OS-shell boundary defined in [ARCHITECTURE_UPGRADE.md](ARCHITECTURE_UPGRADE.md): **Kotlin only reads Health Connect and returns raw DTOs; Dart owns matching, deduplication, streak math, and Drift writes.**

### 5.1 Android Kotlin Layer (`android/.../optional/`)
- Use Jetpack **`androidx.health.connect:connect-client`**.
- Keep zero habit/streak/PR logic in Kotlin.
- Expose minimal methods via `pigeons/native_bridge.dart`:

```dart
class ExternalWorkoutDto {
  final String externalId;
  final String dataOrigin;
  final String exerciseTypeName; // map ExerciseSessionRecord constants in Kotlin
  final int startEpochMs;
  final int endEpochMs;
  final double? totalCaloriesKcal;
  final int? avgHeartRateBpm;
  final int? maxHeartRateBpm;
}

@HostApi()
abstract class ForgeNativeApi {
  // ...existing methods...
  HealthConnectStatus getHealthConnectStatus();
  bool requestWorkoutReadPermission();
  List<ExternalWorkoutDto> readWorkoutsSince(int sinceEpochMs);
}
```

### 5.2 Database & Domain Wiring (Drift)
- Extend `workout_sessions` with optional external metadata (unique index on `(external_source, external_id)` to prevent duplicates):
  - `external_source` (`null` | `'health_connect'`)
  - `external_id` (Health Connect `metadata.id`)
  - `data_origin` (e.g., `com.xiaomi.wearable`)
  - `avg_hr_bpm`, `max_hr_bpm`, `calories_kcal`
- Reuse the existing `activity_links` table (add `source_type = 'external_workout'`) to auto-insert into `habit_logs` with `source = 'linked_gym'`.
- After the Drift transaction commits, run `SnapshotWriter` to refresh `today_snapshot.json` and the Glance widget.
- Never write directly to SQLite from Kotlin; trigger `readWorkoutsSince(...)` from Flutter on `AppLifecycleState.resumed` or manual pull.

---

## 6. Direct BLE & Reverse-Engineering (REA) Notes

Only pursue this if Health Connect + bridge apps cannot meet your requirements.

### Why Direct BLE Is Costly
- **Mi Band 8/9/10** encrypt BLE traffic using a **16-byte authentication key** generated during pairing with Mi Fitness.
- On Android 11+, accessing `Android/data/com.xiaomi.wearable/...` is blocked without root, leaving users to extract the key via a temporary rooted setup or cloud token extractor script.
- Only one active BLE owner behaves reliably at a time; a custom BLE client competes with Mi Fitness for notifications, time sync, and firmware management.
- You must maintain chunked binary transfer, protobuf schemas, CRC/framing, and Android background BLE foreground service logic inside Forge.

### When & How to Use Reverse-Engineering (REA)
1. **Check Gadgetbridge first:** Its open-source Xiaomi protobuf implementation already covers most Mi Band 8/9/10 auth, heart rate, steps, and workout summary parsing.
2. **Use REA on the Mi Fitness APK (`com.xiaomi.wearable`)** only when a newer band model or specific workout layout fails to parse:
   - Inspect protobuf message definitions and workout-type enum mappings.
   - Compare raw workout summary dumps with decoded fields to verify units (seconds vs. ms, kcal vs. cal, local vs. UTC timestamps).
3. **Fallback option:** Keep Gadgetbridge as the BLE transport and have Forge read either Health Connect or Gadgetbridge's exported data instead of embedding the BLE stack inside Forge.

---

## 7. iOS Note (Future)

Health Connect is Android-only. If Forge adds iOS later:
- Read workouts from **Apple HealthKit** (`HKWorkoutType`, filtered by Mi Fitness / Zepp Life source if desired).
- In **Forge v1**, use a HealthKit React Native library alongside a platform guard (`Platform.OS === 'android'` vs `'ios'`).
- In **Forge 2.0**, implement the same Pigeon `ForgeNativeApi` methods in Swift behind `PlatformService`.

---

## 8. Implementation Checklist

Before writing code, decide:
- [ ] Target **Forge v1** (Expo) now or wait for **Forge 2.0** (Flutter + Kotlin/Pigeon)?
- [ ] Confirm **Mi Band model** and companion app (**Mi Fitness** vs **Zepp Life** vs **Notify** / **Gadgetbridge**).
- [ ] Confirm sync scope: **auto-complete habit only** vs **also save duration / HR / calories**.
- [ ] Define qualifying rules: accepted `exerciseType` list, minimum duration (e.g., 10 min), and whether unscheduled rest-day workouts should count.
- [ ] Confirm Health Connect works on your phone with a test workout visible inside Android **Health Connect → Data & access → Activity → Exercise** before wiring Forge UI.

### Build Verification Steps (Forge v1)
1. Add `react-native-health-connect` + `expo-build-properties` to `package.json` and `app.json`.
2. Add idempotent `markHabitCompletedForDate` helper + sync metadata keys (`syncedWorkoutIds`, `linkedGymHabitId`, `lastSyncedAt`) in MMKV.
3. Implement `src/utils/healthConnect.js` (availability check, permission prompt, fetch & correlate, local-date conversion, deduplication).
4. Add minimal Health Connect controls to [src/pages/settings.jsx](../src/pages/settings.jsx) and foreground sync hook in `App.js`.
5. Rebuild native Android dev client (`npx expo prebuild --platform android` → `npx expo run:android`).
6. Test end-to-end: record short test workout on Mi Band → sync to Mi Fitness → confirm entry in Health Connect → open Forge → confirm Gym habit checks off once and does **not** un-check on second sync.
