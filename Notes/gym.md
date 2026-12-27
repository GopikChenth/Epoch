# Forge 2.0 — Gym Tracker Specification

Product, data, and UX specification for the **Gym** pillar planned in [ARCHITECTURE_UPGRADE.md](ARCHITECTURE_UPGRADE.md).

## Core Principle

Ask the user for **as few inputs as possible** between sets, and **auto-calculate everything interesting** in the background. The real competitor to a gym tracker isn't another fitness app—it's Apple Notes, paper, or quitting logging altogether because typing with sweaty hands during a 90-second rest feels tedious.

---

## 1. Stats to Track

### A. Raw Inputs (User-Entered)

Only show the columns that match the exercise's `tracking_type`:

| `tracking_type` | Required Inputs | Optional Inputs |
|---|---|---|
| `reps_weight` | `weight`, `reps` | `set_type`, `rpe`/`rir`, `side` |
| `reps_only` | `reps` | `+added_weight` / `-assisted_weight`, `set_type`, `rpe`/`rir` |
| `duration` | `duration_seconds` | `weight`, `set_type` |
| `distance_time` | `distance_m`, `duration_seconds` | pace (auto-calculated), notes |

**Session-level fields:**
- `template_id` (routine used, nullable for ad-hoc Quick Start sessions)
- `started_at_utc` / `ended_at_utc` (auto-captured)
- `local_date` (`YYYY-MM-DD`, timezone-safe)
- `bodyweight_kg` (optional, pre-filled from latest entry if available)
- `notes` (optional short session note)

**Set types (`set_type`):**
- `warmup` — excluded from PRs, working volume, and effective set counts
- `working` — default for all new sets
- `dropset` — counts as volume; handle separately or exclude from 1RM PRs
- `failure` — included in PRs, volume, and effective set counts

**Optional / progressive-disclosure inputs (hidden by default):**
- `rpe` (1–10) or `rir` (reps in reserve, user-selected effort mode)
- `side` (`both` | `left` | `right`) for unilateral exercises and imbalance tracking
- `superset_group_id` to group alternating exercises
- `pin_note` on the **exercise** itself (persistent setup cues like *"seat pin 4, cable height 7"*), separate from one-off session notes

### B. Derived Stats (Auto-Calculated — Zero Extra Input)

- **Progressive overload deltas:** change vs. the most recent completed session for the same exercise (weight, reps, or working volume).
- **Personal Records (PRs):**
  - **Max Weight:** heaviest load lifted in a valid non-warmup set
  - **Best Set Volume:** highest `weight × reps` in a single non-warmup set
  - **Estimated 1RM (e1RM):** Epley formula `weight × (1 + reps / 30)` — computed only for sets with `1 <= reps <= 12` (to avoid high-rep drift) and excluding `warmup`
  - **Rep PR at Weight:** most reps ever performed at a specific weight
- **Volume (Tonnage):** `sum(weight × reps)` across non-warmup sets, rolled up per exercise, per session, and per week.
- **Effective sets per muscle group per week:** count non-warmup sets per `primary_muscle` (and optionally `0.5` credit per `secondary_muscle` for compounds like bench press or rows).
- **Consistency & pacing:** workouts per week, streak/adherence against `active_weekdays_mask`, total workout duration, average rest time, and muscle recovery recency (e.g., *"Last hit legs 5 days ago"*).

### C. Body & Recovery Stats (Separate Tab — Never Mid-Workout)

- **Bodyweight:** daily/periodic entry with a **7-day rolling average** so water-weight fluctuations don't distort trends.
- **Body measurements:** waist, chest, arms, thighs, shoulders, hips (all optional).
- **Progress photos:** optional, stored locally only.
- **Pre-workout check-in (optional):** quick `1–5` sleep, energy, or soreness tag before starting.

### D. Intentionally Skipped for v1

- Exact lift tempo (e.g., `3-1-1-0`)
- Bar speed / velocity-based training metrics
- Calorie burn estimates (unreliable without wearable sensors)
- Social feeds, leaderboards, and public profiles

---

## 2. Calculation & Data Rules

- **Canonical units:** store all weights in `kg` and distances in `m` in SQLite; convert strictly at the UI layer using the user's `weight_unit` (`kg` / `lb`) and `distance_unit` (`km` / `mi`) preference.
- **Warmup exclusion:** `set_type = 'warmup'` is always excluded from PR detection, e1RM, working tonnage, and weekly muscle-set totals.
- **Bodyweight exercises (`reps_only`):** default tonnage uses `session.bodyweight_kg` (if present) plus any signed load offset (`+added` or `-assisted`). If no bodyweight is logged, track reps-only PRs and avoid misleading `0 kg` volume graphs.
- **Default weight increment:** configurable per equipment type (e.g., `2.5 kg` barbell, `2 kg` / `5 lb` dumbbell, `5 kg` cable/machine), overridable per exercise.
- **PR evaluation:** detect PRs at set-completion time against all prior *completed* sessions (never against an incomplete draft or deleted session); flag `is_pr = true` and `pr_types` so the UI can show badges without re-scanning full history.
- **Secondary muscle credit:** keep raw `primary_muscle` counts exact; clearly label fractional secondary-muscle credit (`0.5×`) if shown in weekly charts.

---

## 3. UX & Retention Principles (Making People Actually Use It)

1. **Pre-fill everything from last time.**
   When opening a routine, show a subtle **Prev** column (e.g., `60 × 8`) and pre-populate the next set's inputs from the previous completed session. Repeating or logging a set takes **one tap on the checkmark**.
2. **Design for one-handed, mid-set speed.**
   - Place primary controls and `+`/`-` steppers inside the bottom thumb zone with generous tap targets.
   - Use equipment-aware `+`/`-` increments instead of forcing keyboard entry for minor weight/rep tweaks.
   - Completing a set **automatically starts the rest timer** (no extra tap).
   - Keep the screen awake during active sessions and expose live rest controls (**Pause**, **+30s**, **Skip**) in the notification/lock screen via the Android `ForegroundService` outlined in [ARCHITECTURE_UPGRADE.md](ARCHITECTURE_UPGRADE.md).
3. **Show a "beat this" micro-goal inline.**
   Next to the active set, show a one-line cue: *"Last: 60 kg × 8 — aim for 60 × 9 or 62.5 × 8"*. That turns raw logging into immediate progression feedback.
4. **Handle real-world gym chaos effortlessly.**
   - **1-tap Swap Exercise:** when a machine is taken, suggest alternatives sharing the same `primary_muscle` and compatible equipment (preserving session flow; optionally ask *"This workout only or update template?"*).
   - **Quick Start (empty workout)** and **Repeat Last Workout** without forcing template setup first.
   - **Easy copy / delete / reorder** for sets and exercises mid-session.
   - **Crash-proof draft persistence:** write every set tap to SQLite immediately so OS kills or dead batteries never lose an active workout.
5. **Eliminate blank-state onboarding.**
   - Bundle 3–5 ready-to-use starter templates (*Full Body 3×*, *Upper / Lower 4×*, *Push / Pull / Legs*) so a new user can start logging within 20 seconds.
   - Support CSV import from Strong / Hevy later to remove switching friction.
6. **Use progressive disclosure.**
   - Default live set row stays strictly: `Set | Prev | Weight | Reps | ✓`.
   - Hide `RPE`/`RIR`, `warmup`/`dropset`/`failure` selectors, unilateral `L/R`, plate calculator, and body measurements behind a tap or Settings toggle.
7. **Celebrate wins *during* the workout, and leverage Forge's habit loop.**
   - Trigger a subtle haptic + gold PR badge the moment a PR set is checked off.
   - Show a crisp post-workout summary card: duration, completed sets, total volume, PRs hit, and optional share/save image.
   - **Forge's retention edge:** connect completed workouts to the user's Gym habit via `activity_links` so streaks auto-tick, scheduled rest days (`active_weekdays_mask`) never break streaks unfairly, streak freezes cover sick/travel weeks, and completed sessions earn gem milestones.
8. **Build trust through zero-friction access.**
   - Offline-first with no forced account signup or multi-screen questionnaire before logging the first set.
   - Keep core logging, templates, history, and JSON/CSV backup export unrestricted.

---

## 4. Live Workout Screen Sketch

```text
┌─────────────────────────────────────────┐
│ Push Day A      00:24:18      [Finish]  │
├─────────────────────────────────────────┤
│ Bench Press (Barbell)              [⋯]  │  ← Swap, Notes/Pin, Add Set, Superset
│ Pin: Rack notch 6                       │  ← Persistent exercise pin_note
│ Next target: 60 × 9  or  62.5 × 8       │  ← Auto "beat last time" cue
│                                         │
│ Set   Prev     Weight   Reps      ✓     │
│  W    40 × 8   [40]     [8]      [✓]    │  ← Optional tag tap on Set cell
│  1    60 × 8   [60]     [8]      [✓] 🏆 │  ← Instant PR badge + haptic
│  2    60 × 8   [60]     [8]      [ ]    │  ← Pre-filled; 1 tap logs + starts rest
│  + Add Set                              │
├─────────────────────────────────────────┤
│ Rest 01:12  [-15s] [Pause] [+30s] [Skip]│  ← Sticky thumb-zone bar (synced to OS)
└─────────────────────────────────────────┘
```

- Tapping a **Set** number cycles or opens a popover for `W` (warmup), `D` (dropset), `F` (failure), or delete.
- Long-pressing or tapping weight/reps reveals `-` / `+` steppers using the exercise's default increment alongside numeric input.
- The **⋯** menu holds low-frequency actions (*Swap Exercise*, *View History / PRs*, *Edit Pin Note*, *Plate Calculator*, *Link Superset*, *Reorder*).

---

## 5. Schema Alignment with `ARCHITECTURE_UPGRADE.md`

Additions applied to section **5C. Gym Module** in [ARCHITECTURE_UPGRADE.md](ARCHITECTURE_UPGRADE.md):

| Table | Addition | Purpose |
|---|---|---|
| `exercises` | `primary_muscle`, `secondary_muscles` (nullable JSON/CSV), `weight_increment_kg`, `pin_note` | Accurate weekly muscle-set rollups, smart Swap suggestions, equipment-aware steppers, persistent machine setup notes |
| `template_exercises` | `superset_group_id` (nullable) | Persist paired alternating exercises in templates |
| `workout_sets` | `distance_m`, `rir`, `side`, `superset_group_id`, `pr_types` | Complete `distance_time` support, optional `RIR` effort tracking, unilateral `L/R` sets, live supersets, fast PR badge lookup |
| `body_metrics` *(optional)* | `local_date`, `bodyweight_kg`, `waist_cm`, `chest_cm`, `arms_cm`, `thighs_cm`, `energy_rating`, `soreness_rating`, `notes` | Powers bodyweight 7-day rolling average, measurements, and optional pre-workout readiness outside the live logger |
| Prefs (`shared_preferences`) | `gym_weight_unit` (`kg`/`lb`), `gym_distance_unit` (`km`/`mi`), `gym_effort_mode` (`none`/`rpe`/`rir`) | Display conversion and progressive disclosure without altering canonical stored units |

---

## 6. High-Leverage MVP Rollout Order

1. **Core fast logger:** starter templates, Quick Start empty session, persistent draft recovery, pre-filled previous values, 1-tap set completion, auto rest timer.
2. **Mid-workout ergonomics:** Android `ForegroundService` lock-screen rest controls, keep-screen-awake, 1-tap Swap Exercise, repeat last workout.
3. **Progression & feedback:** PR detection (excluding warmups), inline "beat this" cue, post-workout summary card, per-exercise overload/e1RM chart (`fl_chart`).
4. **Forge integration:** `activity_links` (workout → habit auto-tick, streak, gems, freezes) + weekly effective sets per muscle group heatmap/summary.
5. **Opt-in extras:** `RPE`/`RIR`, unilateral `L/R`, supersets, plate calculator, `body_metrics` tab, Strong/Hevy CSV importer.
