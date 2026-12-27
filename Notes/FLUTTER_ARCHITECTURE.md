# Epoch Flutter architecture

**Status** — The Flutter foundation and Today page are implemented. See the [current code map](../README.md) for the files that exist today. The full structure below is the proposed design for later stages.

**Recommendation** — Build one Flutter app organized by feature. Within each feature, use MVVM (Model–View–ViewModel) with Riverpod for screen state and dependency injection, and Drift over SQLite for durable data. Add separate Dart rules and workflows where they make complicated behavior easier to test.

The simplest way to navigate the project is to ask **which feature owns the behavior**, then **what kind of change you need to make**. For example, the color of a streak badge belongs in the UI. Whether Wednesday counts toward a streak belongs in the habit rules.

## 1. Scope

- Habits, study, gym, projects and standalone tasks work offline without an account.
- Android and Windows each have their own local database. Changes on one device do not automatically appear on the other. Use versioned JSON backups for manual transfer.
- Cloud sync, authentication, Mi Band, Health Connect and direct Bluetooth integration are outside the current scope.
- Project tracking starts with manual entries. GitHub monitoring is an optional future network feature. The local project tracker must work without it.
- Keep the Forge and Grit import requirements from the [original blueprint](ARCHITECTURE_UPGRADE.md). Treat the React Native examples as legacy references.

## 2. Read the project from the outside in

```text
epoch/
├── Notes/                        Planning documents
├── pubspec.yaml                  Flutter dependencies, assets and app version
├── analysis_options.yaml         Static analysis and lint rules
├── assets/                       Fonts, icons and starter workout templates
├── lib/                          Flutter and Dart application code
│   ├── main.dart                 Starts Flutter and installs Riverpod's ProviderScope
│   ├── app/                      Connects the features into one application
│   │   ├── epoch_app.dart        Root MaterialApp.router widget
│   │   ├── router.dart           GoRouter routes and deep links
│   │   ├── adaptive_shell.dart   Phone bottom bar and desktop navigation rail
│   │   ├── providers.dart        Shared database and platform dependencies
│   │   └── theme/                Palettes, typography and spacing
│   ├── features/                 User-facing functionality
│   │   ├── today/                Daily summary across features
│   │   ├── habits/               Schedules, completions, streaks, freezes and gems
│   │   ├── study/                Subjects, topics, goals and focus sessions
│   │   ├── gym/                  Exercises, routines, workouts and personal records
│   │   ├── projects/             Projects, milestones and dependency tracking
│   │   ├── tasks/                Standalone tasks and tasks linked to other features
│   │   ├── analytics/            Historical summaries and trends
│   │   └── settings/             Preferences and backup controls
│   ├── workflows/                Actions that coordinate more than one feature
│   │   ├── finish_study_session.dart
│   │   └── finish_workout.dart
│   ├── shared/                   Behavior or UI reused by multiple features
│   │   ├── time/                 Clock, local dates and weekday conventions
│   │   ├── timers/               Countdown, stopwatch, pause and recovery
│   │   └── widgets/              Reusable controls and common empty states
│   ├── data/                     Storage shared by the entire app
│   │   ├── database/             Drift database registration and migrations
│   │   └── backup/               Versioned export, validation and legacy import
│   └── platform/                 Dart interfaces for device capabilities
│       ├── android/              Pigeon adapters for native Android operations
│       └── windows/              Tray, window and notification adapters
├── pigeons/                      Typed Dart–Kotlin interface definitions
├── android/                      Android host, Kotlin receivers and widgets
├── windows/                      Windows host and native build configuration
├── test/                         Rule, repository, workflow and widget tests
└── integration_test/             Full user journeys on a device or desktop
```

**Start small.** Create folders as the first behavior needs them. A simple settings screen can use a view, a view model and a preferences repository. It does not need a separate workflow for every switch.

### Why there are two places called data

The app owns **one database**. The feature owns **the meaning of its records**. For example, `lib/data/database/app_database.dart` registers all tables and upgrades the database between releases. The habits folder defines the habit tables and queries. A change to habit history involves those feature files plus a database migration if stored data changes.

## 3. Inside one feature

Use Habits as the example. Each line describes the responsibility of one file.

```text
lib/features/habits/
├── habits_providers.dart             Connects the repository and view model
├── presentation/
│   ├── habits_screen.dart            Draws the list and forwards taps
│   ├── habits_view_model.dart        Exposes screen state and handles user actions
│   └── widgets/
│       ├── habit_tile.dart           Displays one habit
│       └── streak_badge.dart         Displays the calculated streak
├── domain/
│   ├── habit.dart                    Plain Dart model for a habit
│   ├── streak_calculator.dart        Counts eligible days and handles freezes
│   ├── reward_rules.dart             Determines eligible gem milestones
│   └── habit_repository.dart         Describes the reads and writes Habits supports
├── application/
│   └── record_completion.dart        Coordinates logging and milestone awards
└── data/
    ├── habit_tables.dart             Defines stored columns, keys and constraints
    ├── habit_dao.dart                Runs Drift queries and watches for changes
    └── drift_habit_repository.dart   Implements the repository using those queries
```

| Term | Plain-English meaning | Epoch example |
|---|---|---|
| View | What the user sees and taps | The habit list and its checkboxes |
| View model | What the screen needs to show and how it responds | Selected date, saving state and retry action |
| Provider | How Riverpod supplies an object or observable value | Give the screen today's habits and refresh it when records change |
| Domain rule | A decision that can be tested without Flutter | Does a scheduled rest day break a streak? |
| Application action | A sequence of steps that must work together | Complete a habit and grant an eligible reward once |
| Repository | The operations available to the rest of the app | Watch habits for a date or record a completion |
| DAO | Data access object containing database queries | Read logs for a calendar month |

The view model can be a Riverpod Notifier. Use a stream provider directly for a simple read-only view. Add an application action when several writes or decisions belong together. Keep calculations in plain Dart so tests can run without rendering a screen.

## 4. Follow one tap through Epoch

Imagine a user links Physics to a habit called **Study 25 minutes**. They already studied 10 minutes today. They finish another 15-minute session.

```text
Study screen → Study view model → FinishStudySession
                                         │
                               One database transaction
                               ├── Save the 15-minute session
                               ├── Recalculate today's Physics total
                               ├── Record the linked completion at 25 minutes
                               └── Apply any newly earned milestone reward
                                         │
                                       Commit
                                         │
                     Drift streams → Riverpod → Study, Habits and Today
```

The workflow uses the Study and Habits repositories through the same database transaction. Study never calls the Habits screen. Today reads the updated summaries without keeping a second editable copy. Native widget refresh happens after commit and can be retried independently.

**What if Finish is tapped twice?** Give the session a stable ID. Only the first transition to completed applies its effects. A unique reward key prevents duplicate payouts.

**What if the user corrects 15 minutes to 5?** Recalculate the linked total. At 15 minutes, that link no longer qualifies. Preserve a separate manual checkmark or another qualifying activity. Decide the historical reward policy before implementing retroactive edits.

## 5. What survives closing the app?

| Storage | What belongs there |
|---|---|
| Drift / SQLite | Habit history, gem ledger, study sessions, active timers, workout drafts, projects and tasks |
| Riverpod or local widget state | Selected tab, filters, expanded panels, loading state and the displayed timer tick |
| Shared preferences | Theme, display units and window bounds |
| Native snapshot | A replaceable copy of today's summary for Android widgets |
| JSON backup | Portable, versioned user data for restore or manual device transfer |

### Rules that prevent lost or inconsistent data

1. **Keep schedule history.** Store the date each schedule takes effect. Switching to weekdays next month must preserve last month's streak calculation. Store UTC timestamps for exact events and the assigned local date for calendar history.
2. **Keep the reason a habit is complete.** Track manual and linked contributions separately. Derive one daily result per habit. Record awards, purchases and refunds in a gem ledger with unique operation IDs.
3. **Recover timers from saved facts.** Persist the timer ID, associated session, mode, running or paused state, elapsed time and last start time. Store a target for countdowns. Recalculate the display when the app reopens. Study and gym can share the math while keeping separate instances.
4. **Save workouts as they happen.** Persist each checked set and the actual exercise order. Editing a template must preserve finished workouts. Recalculate affected personal records after history edits.
5. **Acknowledge native actions after commit.** Android queues widget actions with unique IDs. Dart applies them once, commits, then acknowledges those IDs. A crash before acknowledgement makes replay safe. Kotlin handles OS interactions while Dart owns streak and reward rules.
6. **Validate restores before writing.** Check backup version, IDs and relationships. Make a recovery backup before replacing local data. Apply the restore in one transaction, then refresh reminders and widgets. For the first release, prefer explicit full restore over automatic merging.

## 6. Where would I make a change?

Paths in this table start inside `lib/`.

| I want to… | Start here |
|---|---|
| Change the accent color everywhere | `app/theme/` |
| Change phone navigation or the desktop sidebar | `app/adaptive_shell.dart` |
| Change how a habit card looks | `features/habits/presentation/widgets/habit_tile.dart` |
| Fix a streak after a scheduled day off | `features/habits/domain/streak_calculator.dart` |
| Change how study time completes a habit | `workflows/finish_study_session.dart` and the linked habit rules |
| Fix both timers after reopening Epoch | `shared/timers/` |
| Change the personal record formula | `features/gym/domain/` |
| Add a task with no project | `features/tasks/` with an optional project reference |
| Add a persisted study goal | `features/study/data/` and `data/database/` migrations |
| Change what appears on the dashboard | `features/today/` |
| Support an older Forge export | `data/backup/` |

## 7. How to start when development is approved

Build one complete habit flow first. Start with creating a habit, marking it complete, reopening Epoch and seeing the same result on Today. This exercises navigation, UI state, persistence and reactive reads before other modules depend on them.

Mirror the important source paths under `test/`. For example, `test/features/habits/domain/streak_calculator_test.dart` should cover off-days, freezes and schedule changes. Add database tests for duplicate actions and failed restores, then device tests for timer recovery and Android widget actions.

Before implementing rewards and backups, settle three product rules.

- Can a new streak earn the same seven-day milestone again after a reset?
- If a historical edit removes eligibility for gems already spent, what happens to the balance?
- Does a study session crossing midnight count toward its start date or split across both dates?

## References

The Flutter team recommends separating UI and data access and using views, view models and repositories. Its domain layer is optional. Epoch's feature folders, shared workflows and local storage rules are project-specific choices. See [Flutter architecture recommendations](https://docs.flutter.dev/app-architecture/recommendations) and the [Flutter architecture guide](https://docs.flutter.dev/app-architecture/guide).

For product requirements, see the [architecture blueprint](ARCHITECTURE_UPGRADE.md), [study guide](STUDY_TRACKER.md), [gym specification](gym.md) and [project tracker](PROJECT_TRACKER.md). This guide takes precedence for the current local-only scope.
