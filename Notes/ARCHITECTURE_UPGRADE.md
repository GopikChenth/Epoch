# Forge 2.0 — Architecture Upgrade Blueprint

Blueprint for recreating **Forge** in a new repository as a unified, offline-first **Habits + Study + Gym + Project Tracker** targeting **Android** and **Windows Desktop** (with an easy future path to **iOS**).

---

## 1. Current Forge Baseline & Problems to Fix

Current Forge is a React Native / Expo app (`expo ~54`, `react-native 0.81.5`, `zustand`, `react-native-mmkv`) built around two core modules: **The Anvil** (habits) and **Ingot List** (one-off tasks).

### Features Worth Preserving
- **The Anvil** daily progress dashboard & retro-toggleable weekly/monthly calendar
- **Custom weekday schedules** (`activeWeekdays` — off-days excluded from streak penalties)
- **Gem reward economy** (+5 gems per 7-day streak milestone, history-aware)
- **Streak Freeze system** (5 gems each, manual yesterday freeze or long-press past calendar date, refundable)
- **Ingot List** quick one-off task management
- **Theme presets** (`veridian-forge`, `serpents-watch`, `obsidian-steel`, `original-forge`)
- **JSON backup export/import** (`forge-export-v1` + legacy Grit-style import)
- **Haptics & daily reminders**

### Bottlenecks in the Current Repo to Eliminate
- **Flat KV persistence (`src/utils/storage.js`)**: MMKV stores entire arrays as JSON blobs with no web/desktop fallback. Poor fit for relational workout sets, PR history, study sessions, and nested projects.
- **Duplicated domain logic**: Date formatting, weekday scheduling, streak calculation, and gem math are duplicated across `src/context/habitStore.js`, `src/utils/dataTransfer.js`, and `src/context/utils.js`.
- **Monolithic store (`src/context/habitStore.js`, 1,048 lines)**: Business rules, validation, normalization, migration, and state updates live in one file.
- **Hardcoded notifications (`src/utils/notifications.js`)**: Single 20:00 daily trigger that ignores `activeWeekdays` and per-habit reminder times.
- **Unused/legacy bloat**: e.g., `react-native-draggable-flatlist` installed without active use, outdated design notes in `forge.md` / `ingot.md`.

---

## 2. Target Tech Stack

**Core Stack:** `Flutter + Drift (SQLite) + Riverpod + Thin Native Kotlin Layer (Android) via Pigeon`

| Layer | Technology | Replaces in Forge v1 | Responsibility |
|---|---|---|---|
| **UI & App Shell** | **Flutter (Dart)** | React Native + Expo + `PagerView` | Single codebase for Android, Windows Desktop (and iOS later). Adaptive mobile/desktop layouts, themes, heatmaps, animations. |
| **Database** | **Drift (SQLite)** | `react-native-mmkv` JSON blobs | Type-safe relational local DB, compile-checked queries, migrations, and reactive `watch()` streams. Works offline identically on mobile and desktop. |
| **State & DI** | **Riverpod** | Zustand + React Context | Wires Drift streams to UI, holds transient state (active tab, filters, unsaved workout draft, timer ticks), injects repositories/bridges cleanly. |
| **Android OS Layer** | **Thin Native Kotlin** (`android/`) | `expo-notifications` | Strictly OS-level integrations with zero business logic: Foreground Service timers, exact `AlarmManager` reminders, Jetpack Glance widget, optional Quick Settings Tile / NFC / Health Connect. |
| **Dart ↔ Kotlin Bridge** | **Pigeon** | N/A | Generates type-safe Dart + Kotlin (and future Swift) IPC interfaces from a single schema file — no untyped `MethodChannel` string keys. |
| **Navigation** | **`go_router`** | Manual `activePage` state | Typed routes, nested desktop shells, and deep links (e.g., tapping a widget or NFC tag opens a specific workout/timer). |
| **Charts** | **`fl_chart`** (+ custom `CustomPainter`) | None | Gym PR/volume graphs, study time trends, and contribution heatmaps. |
| **Tiny Prefs** | **`shared_preferences`** | MMKV theme key | Active theme ID, onboarding flag, window size/position prefs, last backup path. |
| **Backup / Serialization** | **`freezed` + `json_serializable` + `file_picker` + `share_plus`** | Manual sanitizers in `dataTransfer.js` | Versioned JSON export/import and `forge-export-v1` migration. |
| **Desktop Extras** | **`window_manager` + `tray_manager`** | N/A | Persistent window bounds, minimize-to-tray background timer mode on Windows. |
| **Testing** | **`flutter_test`** | None | Fast pure-Dart unit tests for streak, freeze, gem, PR, and migration engines. |

### Why This Stack
- **PC efficiency**: Flutter AOT compiles to a lean native Windows executable (~25–45 MB, ~0.5–1.5 s cold start, ~60–150 MB idle RAM) — lighter than JVM desktop and Electron.
- **Fast UI iteration**: Stateful hot reload + mature `pub.dev` ecosystem for charts, drag-and-drop boards, calendars, and desktop utilities.
- **Native Android power without abandoning Flutter**: Writing a small (~200–400 line) Kotlin layer via Pigeon eliminates Flutter’s two biggest mobile weaknesses:
  1. No headless Flutter engine woken up for scheduled background reminders/checks.
  2. Direct access to Android APIs (exact alarms, Foreground Services, Glance widgets, Quick Settings tiles, NFC, Health Connect) without waiting on third-party plugins.

> **Future iOS Note**: If iOS is added later, Pigeon generates **Swift** stubs from the same `.dart` contract file for WidgetKit, Live Activities, `UNUserNotificationCenter`, and HealthKit. (Requires macOS/Xcode or a macOS CI runner.)

---

## 3. System Architecture & Platform Boundaries

```mermaid
flowchart TD
    UI["Flutter UI (Screens, Adaptive Nav, Themes, Charts, Heatmaps)"]
    RP["Riverpod Providers & Controllers (Transient State + DI)"]
    DOM["Pure Dart Domain Engines (Streaks, Gems, PRs, Timer Math)"]
    DB["Drift SQLite Database (Single Source of Truth)"]
    SNAP["today_snapshot.json (Read-Only Cache for OS)"]
    OUT["pending_actions.json (Offline Action Outbox)"]
    PIG["Pigeon Type-Safe Bridge"]

    subgraph Android ["Android Native Kotlin (No Business Logic)"]
        SVC["ForegroundService (Study / Gym Rest Timer)"]
        ALM["AlarmManager + BroadcastReceiver (Exact Weekday Reminders)"]
        GL["Jetpack Glance Home-Screen Widget"]
        OPT["Optional: TileService / NFC / Health Connect"]
    end

    subgraph Windows ["Windows Desktop (Dart Plugins)"]
        TRAY["tray_manager + window_manager"]
        WINN["Local Desktop Notifications"]
    end

    UI <--> RP
    RP --> DOM
    RP <--> DB
    RP --> SNAP
    OUT --> RP
    RP <--> PIG
    PIG <--> Android
    PIG -.-> Windows
    SNAP --> GL
    SNAP --> ALM
    SNAP --> OPT
    GL --> OUT
    ALM --> OUT
```

### Snapshot + Action Outbox Pattern (Critical Invariant)
To avoid **waking a headless Flutter engine** or letting two processes **fight over Drift’s SQLite file**:

1. **Snapshot (`today_snapshot.json`)**: After any commit affecting today's habits, streaks, active routine, or gems, Flutter atomically writes a small JSON file to app-private storage (and triggers a Glance widget refresh via Pigeon).
2. **Read directly in Kotlin**: `Glance` widgets, `BroadcastReceiver` reminders, and `TileService` read `today_snapshot.json` directly in native Kotlin — instant, tiny RAM, zero Flutter engine startup.
3. **Action Outbox (`pending_actions.json`)**: If the user taps *"Complete Habit"* or *"+30s Rest"* from a widget/notification while Flutter is killed, Kotlin appends a timestamped action event to `pending_actions.json` (and updates the displayed snapshot optimistically).
4. **Replay on resume**: On app launch / `AppLifecycleState.resumed`, Flutter replays `pending_actions.json` into Drift inside a single transaction, clears the outbox, and regenerates the canonical `today_snapshot.json`.

> **Rule of Thumb**: Never duplicate streak, gem, or PR calculations in Kotlin. Keep Kotlin strictly as a thin OS shell.

---

## 4. Recommended Repository Structure

Create a **new repo** (e.g., `forge_app`) with a feature-first layout:

```text
forge_app/
├── pigeons/
│   └── native_bridge.dart           # Single source of truth for Dart <-> Kotlin/Swift API
├── lib/
│   ├── main.dart                    # Bootstrap (ProviderScope, window_manager, lifecycle replay)
│   ├── app/
│   │   ├── router.dart              # go_router routes & adaptive ShellRoute (BottomNav / Rail)
│   │   └── theme/
│   │       ├── forge_theme.dart     # ThemeExtension tokens (migrated from Forge v1 themes.js)
│   │       └── presets.dart         # veridian-forge, serpents-watch, obsidian-steel, original-forge
│   ├── core/
│   │   ├── time/                    # Single local-date helper (YYYY-MM-DD, weekday math)
│   │   ├── domain/                  # Pure Dart calculators (zero Flutter/Drift imports!)
│   │   │   ├── streak_engine.dart
│   │   │   ├── gem_engine.dart
│   │   │   ├── pr_engine.dart
│   │   │   └── timer_math.dart      # Computes remaining time from startedAtUtc + duration
│   │   └── transfer/
│   │       ├── export_schema.dart   # forge-export-v2 (freezed/json)
│   │       └── legacy_importer.dart # Imports forge-export-v1 & Grit backups
│   ├── data/
│   │   ├── db/
│   │   │   ├── app_database.dart    # Drift database + schema migrations
│   │   │   ├── tables/              # habits, study, gym, projects, links, gems
│   │   │   └── daos/                # Per-domain reactive queries
│   │   └── sync/
│   │       ├── snapshot_writer.dart # Writes today_snapshot.json
│   │       └── outbox_replayer.dart # Replays pending_actions.json into Drift
│   ├── platform/
│   │   ├── native_bridge.g.dart     # Generated by Pigeon
│   │   └── platform_service.dart    # Unified facade (Android Kotlin vs Windows plugins)
│   └── features/
│       ├── anvil/                   # Unified Today dashboard (habits + study + gym + tasks)
│       ├── habits/                  # Habit CRUD, weekday schedule, freeze UI, calendar sheet
│       ├── study/                   # Subjects, topics, focus timer, session history, exam countdown
│       ├── gym/                     # Split templates, exercises, live workout logger, PR graphs
│       ├── projects/                # Projects, milestones, tasks (upgraded Ingots), kanban/list
│       ├── analytics/               # Cross-domain heatmaps, weekly review, gem ledger view
│       └── settings/                # Theme picker, reminders/permissions, backup export/import
├── android/
│   └── app/src/main/kotlin/.../forge/
│       ├── bridge/                  # Pigeon implementation
│       ├── timer/                   # ForegroundService + notification actions (Pause/+30s/Skip)
│       ├── reminders/               # AlarmManager + BroadcastReceiver + BootReceiver
│       ├── widget/                  # Jetpack Glance home-screen widget
│       └── optional/                # TileService, NfcAdapter handler, Health Connect client
└── test/
    ├── domain/                      # streak_engine, gem_engine, pr_engine tests
    └── transfer/                    # forge-export-v1 migration fixture tests
```

---

## 5. Relational Database Schema (Drift / SQLite)

Use **local date strings (`YYYY-MM-DD`)** for daily calendar/streak keys (preserving Forge v1's timezone-safe convention), and **UTC ISO-8601 / epoch ms** for exact timestamps (`started_at_utc`, `created_at_utc`).

### A. Habits, Gems & Cross-Domain Glue
- **`habits`**: `id`, `title`, `description`, `active_weekdays_mask` (7-bit int bitmask, e.g. Mon–Fri = `0b0111110`), `reminder_enabled`, `reminder_hour`, `reminder_minute`, `start_date`, `sort_order`, `archived_at_utc`, `created_at_utc`
- **`habit_logs`**: `(habit_id, local_date)` PK, `status` (`completed` | `frozen`), `source` (`manual` | `widget` | `linked_study` | `linked_gym` | `linked_project`), `logged_at_utc`
  - *(Merging completed + frozen into one indexed table eliminates duplicate arrays and makes calendar range queries instant.)*
- **`rewarded_milestones`**: `(habit_id, milestone_days)` PK, `gems_awarded`, `claimed_at_utc`
- **`gem_ledger`**: `id`, `delta` (`+5`, `-5`, etc.), `reason` (`streak_milestone` | `freeze_applied` | `freeze_refunded` | `v1_migration` | `bonus`), `ref_type`, `ref_id`, `created_at_utc`
  - *(Current gem balance = `SUM(delta)` — auditable, bug-resistant, and never drifts out of sync with history.)*
- **`activity_links`**: `id`, `source_type` (`study_subject` | `gym_template` | `project`), `source_id`, `target_habit_id`, `min_threshold` (e.g., 25 min study or 1 completed workout auto-ticks the linked habit!)

### B. Study Module
- **`subjects`**: `id`, `name`, `color_hex`, `exam_date` (nullable), `target_weekly_minutes`, `archived_at_utc`
- **`study_topics`**: `id`, `subject_id` FK, `title`, `status` (`todo` | `learning` | `review` | `mastered`), `confidence` (1–5), `next_review_date`, `sort_order`
- **`study_sessions`**: `id`, `subject_id` FK, `topic_id` (nullable FK), `mode` (`pomodoro` | `stopwatch` | `manual`), `started_at_utc`, `ended_at_utc`, `duration_seconds`, `local_date`, `notes`
  - **Timer rule**: Always persist `{ sessionId, startedAtUtc, targetSeconds, pausedRemainingSeconds }` so closing or killing the app never loses a running timer. Never rely solely on `Timer.periodic`.

### C. Gym Module
*(Full product, stat-tracking, UX, and formula spec: [gym.md](gym.md). Store all weights canonically in `kg` and distances in `m`; convert at the UI layer via preferences `gym_weight_unit`, `gym_distance_unit`, and `gym_effort_mode` = `none` | `rpe` | `rir`.)*
- **`exercises`**: `id`, `name`, `primary_muscle`, `secondary_muscles` (nullable), `equipment`, `tracking_type` (`reps_weight` | `reps_only` | `duration` | `distance_time`), `weight_increment_kg` (nullable override), `pin_note` (persistent machine/setup cue), `notes`, `is_custom`
- **`workout_templates`**: `id`, `name`, `active_weekdays_mask`, `default_rest_seconds`, `sort_order`
- **`template_exercises`**: `id`, `template_id` FK, `exercise_id` FK, `sort_order`, `superset_group_id` (nullable), `target_sets`, `target_reps`, `rest_seconds_override`
- **`workout_sessions`**: `id`, `template_id` (nullable FK), `title`, `started_at_utc`, `ended_at_utc`, `local_date`, `bodyweight_kg`, `notes`
- **`workout_sets`**: `id`, `session_id` FK, `exercise_id` FK, `set_index`, `set_type` (`warmup` | `working` | `dropset` | `failure`), `side` (`both` | `left` | `right`), `superset_group_id` (nullable), `weight_kg` (nullable; signed offset for `reps_only`), `reps`, `duration_seconds`, `distance_m`, `rpe` (nullable), `rir` (nullable), `is_pr`, `pr_types` (nullable), `completed_at_utc`
  - *(Makes progressive overload charts, estimated 1RM, weekly effective muscle sets, and PR detection single SQL queries. Always exclude `set_type = 'warmup'` from PRs, e1RM, working volume, and muscle-set totals.)*
- **`body_metrics`** *(optional, separate tab)*: `id`, `local_date`, `bodyweight_kg`, `waist_cm`, `chest_cm`, `arms_cm`, `thighs_cm`, `energy_rating` (1–5), `soreness_rating` (1–5), `notes`

### D. Projects Module (Upgraded Ingots)
> **Extended spec**: See [PROJECT_TRACKER.md](PROJECT_TRACKER.md) for cross-project GitHub portfolio stats, component-level binary/runtime dependency tracking, upstream alert tables (`project_components`, `dependencies`, `component_dependencies`, `upstream_events`), and adoption UX.

- **`projects`**: `id`, `name`, `description`, `color_hex`, `status` (`active` | `paused` | `completed` | `archived`), `due_date`, `sort_order`, `created_at_utc`
- **`milestones`**: `id`, `project_id` FK, `title`, `due_date`, `sort_order`, `completed_at_utc`
- **`tasks`**: `id`, `project_id` (nullable FK — null = standalone **Ingot**), `milestone_id` (nullable FK), `title`, `notes`, `status` (`todo` | `in_progress` | `done`), `priority` (`low` | `medium` | `high`), `due_date`, `sort_order`, `completed_at_utc`, `created_at_utc`
- **`tags`** & **`task_tags`**: optional many-to-many labeling.

---

## 6. Pigeon Contract Sketch (`pigeons/native_bridge.dart`)

Keep the Dart ↔ Kotlin contract small, explicit, and versionable:

```dart
@HostApi()
abstract class ForgeNativeApi {
  // Exact weekday reminders (AlarmManager + BroadcastReceiver)
  bool canScheduleExactAlarms();
  void openExactAlarmSettings();
  void scheduleHabitReminder(ReminderSpec spec);
  void cancelReminder(String reminderKey);
  void rescheduleAllReminders(List<ReminderSpec> specs);

  // Foreground service countdown timer (Study Focus / Gym Rest)
  void startTimerService(TimerPayload payload);
  void pauseTimerService();
  void adjustTimerService(int deltaSeconds);
  void stopTimerService();

  // Glance widget + snapshot sync
  void writeTodaySnapshot(String jsonPayload);
  void refreshHomeWidgets();
  String? consumePendingActionsJson(); // reads & clears outbox atomically

  // Optional future Android extras
  void requestQuickTileSync();
  String? getInitialDeepLink(); // from widget / notification / NFC tag
}
```

> **Windows Desktop implementation**: Provide a Dart `DesktopPlatformService` behind the same `PlatformService` interface using `tray_manager`, `window_manager`, and desktop toast notifications — keeping all Riverpod controllers platform-agnostic.

---

## 7. Theme Tokens (Carried Over from Forge v1)

Preserve all 4 palettes from `src/utils/themes.js` as a Flutter `ThemeExtension<ForgePalette>`:

| Preset ID | Name | Background | Surface | Accent | Accent Strong |
|---|---|---|---|---|---|
| `veridian-forge` | Veridian Forge *(default)* | `#F7F9F7` | `#FFFFFF` | `#3D7061` | `#2D5449` |
| `serpents-watch` | Serpent's Watch | `#07141A` | `#1C3A40` | `#87F414` | `#5DCB16` |
| `obsidian-steel` | Obsidian Steel | `#0F171E` | `#1A242D` | `#5CC7E0` | `#3DA9C5` |
| `original-forge` | Original Forge | `#0D0D0D` | `#171717` | `#FF6B35` | `#FFB800` |

---

## 8. Migration Plan from Forge v1 Backups (`forge-export-v1`)

1. Parse JSON and validate `format == "forge-export-v1"` (or detect legacy Grit shape with `habits` + `habitStatus`).
2. Run inside **one atomic Drift transaction**:
   - Insert each habit with `activeWeekdays` encoded to `active_weekdays_mask`, default reminder time `20:00`.
   - Insert every date in `completedDates` into `habit_logs` with `status = 'completed'`.
   - Insert every scheduled date in `frozenDates` into `habit_logs` with `status = 'frozen'`.
   - Insert `rewardedMilestones` into `rewarded_milestones` (merged with recalculated history milestones, matching Forge v1 rules: +5 gems per 7-day milestone, -5 gems per freeze).
   - Seed `gem_ledger` with a single `v1_migration` entry equal to imported `gems` (or computed history balance if absent).
   - Insert each `ingots[]` entry into `tasks` with `project_id = null` (`status = result ? 'done' : 'todo'`).
3. Verify streak counts & gem balance against unit test fixtures exported from Forge v1.
4. Write fresh `today_snapshot.json` and call `rescheduleAllReminders(...)`.

---

## 9. Adaptive Mobile vs. Desktop UI Strategy

- **Phone (< 600 px width)**: Bottom navigation bar (`Anvil`, `Study`, `Gym`, `Projects`, `More/Settings`), one-handed gym logging controls, bottom sheets.
- **Desktop / Tablet (≥ 840 px width)**: Persistent `NavigationRail` / sidebar + master-detail multi-pane views (e.g., Projects kanban board + task detail drawer, Study timer + topic checklist side by side, Gym history graph alongside workout log).
- **Windows Tray Mode**: Closing minimizes to system tray while a Study timer is running, with quick actions (*Open Forge*, *Pause/Resume*, *Quit*).

---

## 10. Phased Build Roadmap

1. **Phase 0 — Foundation**: Create Flutter repo (Android + Windows enabled), Drift + Riverpod + `go_router`, `ForgePalette` themes, Pigeon setup with a single test ping, CI/test setup.
2. **Phase 1 — Forge v1 Parity (Shippable Baseline)**: Pure Dart `streak_engine` + `gem_engine` with unit tests, Habits + Calendar + Freeze + standalone Ingots (`tasks`), `forge-export-v1` backup importer & `v2` exporter.
3. **Phase 2 — Thin Kotlin Android Layer**: `SnapshotWriter` + `OutboxReplayer`, `AlarmManager` weekday reminders (+ boot reschedule), `ForegroundService` countdown timer, Jetpack Glance home-screen widget.
4. **Phase 3 — Study Pillar**: Subjects, topics, persistent Pomodoro/stopwatch timer (backed by Kotlin Foreground Service on Android + tray timer on Windows), session history, exam countdowns, `activity_links` to habits.
5. **Phase 4 — Gym Pillar**: Exercise library, routine templates, fast live workout logger, auto rest timer, PR detection (`pr_engine`), progressive overload charts (`fl_chart`), `activity_links` to habits.
6. **Phase 5 — Projects Pillar**: Upgrade Ingots into full `projects → milestones → tasks` with list/kanban toggle, drag-and-drop ordering, priorities, due dates, tags.
7. **Phase 6 — Polish & Optional Extensions**: Cross-domain Anvil dashboard & heatmaps, Quick Settings tile / NFC launcher / Health Connect (Kotlin), optional **PowerSync + Supabase** (or simple Supabase sync) for phone ↔ PC sync, optional iOS target + Swift Pigeon slice.

---

## 11. Guardrails & Re-evaluation Trigger

- **Keep Kotlin strictly thin**: If a Kotlin class starts calculating streaks, PRs, or gems, move that logic back to `lib/core/domain/`.
- **Single source of truth for reminders**: Flutter always owns the schedule; Android `BootReceiver` only re-registers alarms from the saved schedule data.
- **No direct cross-process SQLite writes**: Keep OS extensions on `today_snapshot.json` + `pending_actions.json`.
- **Re-evaluation trigger**: If native Android code eventually exceeds ~25–30% of your feature work (e.g., building a full Wear OS companion + multi-screen native experiences), re-evaluate **Kotlin Multiplatform + Compose Multiplatform** for that next major version.
