# Epoch

Epoch is a local Flutter planner for Android and Windows. The home screen shows daily habits and their completion count for the selected date. The plus button adds a habit directly. Tap the checklist icon to open one-time tasks on a separate page with its own progress count. Deleting a habit also removes its history.

Each [habit card](lib/features/habits/presentation/habit_card.dart) shows an optional planned time and a daily streak. Tap a weekday to select it, then tap the ring to change its completion. The chart button opens statistics and edit/delete actions. Planned times do not trigger notifications.

The UI uses Material 3 with expressive_ui_kit, a violet seed color and system light and dark themes. See the [phone](Notes/Today-mobile.png) and [desktop](Notes/Today-desktop.png) previews with example data.
 
## Run locally

Run `flutter pub get`, then `flutter run -d windows` or choose an Android device with `flutter devices` and `flutter run -d <device-id>`. Windows compilation requires Visual Studio's Desktop development with C++ workload.

## Find the code

- [Bootstrap](lib/main.dart) installs Riverpod. [EpochApp](lib/app/epoch_app.dart) sets the theme and opens Today through GoRouter.
- [Today](lib/features/today/presentation/today_screen.dart) adapts to one or two columns. [Providers](lib/features/today/presentation/today_view_model.dart) expose a reactive plan for each calendar date.
- [Planner](lib/features/today/domain/plan.dart) defines the screen's storage operations. [LocalPlanner](lib/features/today/data/local_planner.dart) implements them with Drift.
- [Database](lib/data/database/app_database.dart) registers the habits, habit logs and tasks tables. [Storage](lib/platform/storage.dart) locates the private Android files directory or Windows local app data directory.

Run `flutter analyze` and `flutter test` after changes. If a table changes, update the migration strategy and regenerate bindings with `dart run build_runner build`.

See the [architecture guide](Notes/FLUTTER_ARCHITECTURE.md) for the planned modules. Each installation keeps its own data. Backups, weekday schedules, streak freezes and the later modules are still planned.

