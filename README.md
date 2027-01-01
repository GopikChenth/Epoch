# Epoch

Epoch is a local Flutter planner for Android and Windows. The home screen shows daily habits and their completion count for the selected date. The plus button adds a habit directly. Tap the checklist icon to open one-time tasks on a separate page with its own progress count. Deleting a habit also removes its history.

Each [habit card](lib/features/habits/presentation/habit_card.dart) shows an optional planned time and a daily streak. Tap a weekday to select it, then tap the ring to change its completion. The chart button opens statistics and edit/delete actions. Planned times do not trigger notifications.

The UI uses Material 3 with expressive_ui_kit, a violet seed color and system light and dark themes.
 
## Run locally

Run `flutter pub get`, then `flutter run -d windows` or choose an Android device with `flutter devices` and `flutter run -d <device-id>`. Windows compilation requires Visual Studio's Desktop development with C++ workload.

## Android home screen widgets

Open Epoch once after updating. Hold an empty space on the home screen, choose **Widgets**, then find **Epoch**. Each widget has a compact and a square version. The launcher determines the final cell dimensions.

| Widget | 2×1 | 2×2 |
| --- | --- | --- |
| Habits | Daily completion ring | Scroll through today's scheduled habits. Tap to toggle a check or add one unit toward a goal. |
| Tasks | Tap the next task to finish it, or use **+** to add one | Scroll through today's tasks and reminder times. Tap a task to mark or unmark it. |
| GitHub | Streak and seven days of activity | Streak and ten weeks of activity, with Sunday at the top |
| Gym | Routine and progress ring | Tap each exercise to change its completion. Enable advanced gym tracking first. |

Open GitHub in Epoch to refresh the widget's saved profile or branch heatmap. Without a saved calendar it shows activity across tracked, unarchived branches. Widget actions use the phone's local day. If a widget is still showing yesterday, the first tap refreshes it without saving a check-in.

**Settings → Home screen widgets** switches between wallpaper and app accent colors. App lock hides content and disables check-ins on the home screen. Open Epoch to authenticate and make changes.

## Everyday controls

- Tap the magnifier or press **Ctrl+K** to search local tasks, habits, workouts, and projects, including archived branches.
- Hold **+** or press **Ctrl+N** to open quick add. Android also offers shortcuts when you hold the launcher icon. Quick add uses today’s date.
- Use **Undo** within eight seconds of deleting an entry. Stopping project tracking removes repository-specific credentials. Undo can restore the card and habit link, but you may need to reconnect private access.
- Expand a project and choose **Archive project** from its menu. Open the archive from the GitHub header to restore it. Archiving pauses updates for that tracked branch and leaves your GitHub account unchanged.
- On Android, choose **Reminder sound** in Settings to open the system notification channel shared by tasks and habits.
- Enable **Daily local backups** in Settings to keep the seven latest daily snapshots. Android schedules background work and Windows checks while running. These unencrypted files include private project data. They stay in app storage, so export a separate JSON copy before uninstalling. Disabling the schedule leaves existing backups available under **Restore daily backup**.

## GitHub activity

Open GitHub and tap the account icon for sign-in and Android sync settings. Public repositories also work without signing in.

1. For manual sign-in, select **Token** and create a [fine-grained personal access token](https://github.com/settings/personal-access-tokens/new) for your resource owner. Select all or specific repositories and grant read-only Contents access. Paste the token only into Epoch. Reconnect when it expires.
2. Alternatively, [register a GitHub App](https://github.com/settings/apps/new) with device flow enabled, read-only Contents access and webhooks disabled. Install it on your account or organization and choose its repositories. Enter the public client ID in **GitHub App** or build with `--dart-define=GITHUB_CLIENT_ID=YOUR_CLIENT_ID`. Approve the device code in your browser. Epoch renews expiring device tokens when a refresh token is available. Never enter a client secret.
3. Enable **Include private repositories** if desired. Connecting imports accessible repositories from GitHub's authenticated repository list. New projects follow the default branch and filter by your login. Existing branch filters and habit links are preserved. Login credentials and tracking preferences use device secure storage and are excluded from JSON backups.
4. Open **Manage repositories** to exclude projects, switch to a selection or pick a branch. **Save and sync** applies your choices. Previously saved cards stay on the device. Remove unwanted cards separately. Use **+** to add other branches manually.
5. Use **Sync repositories** for immediate discovery or enable **Hourly sync** on Android to discover new repositories and refresh tracked branches when connected. Android may defer work. For automatic discovery of new private repositories, GitHub must grant the app or token access to them.
6. Expand a branch and choose **Link coding habit**. Each branch can link to one yes/no habit. An explicit branch author takes precedence over the signed-in login. Only scheduled dates from linking onward qualify. Editing the branch author resets the link.

The signed-in **Profile** heatmap reads GitHub’s contribution calendar directly, including its daily totals and intensity levels. Visibility depends on GitHub permissions. Repository exclusions only affect project tracking and the **All branches** view.

Select **All branches** to scan your authored commits across current branches of enabled repositories for the last 365 days. The scan uses UTC dates and counts shared commit hashes once. It can take time on large accounts. Tap the refresh icon to update the selected calendar. Both views use Sunday-first weeks and calculate streaks over the displayed history. Disconnecting clears cached calendars and credentials.

When signed out the overview counts active tracked branches. Individual project cards and habit links still use the selected branch and local dates. Their initial sync reads up to 500 commits per branch. Stop tracking a branch to remove its cached data.

## Find the code

- [Bootstrap](lib/main.dart) installs Riverpod. [EpochApp](lib/app/epoch_app.dart) sets the theme and opens Today through GoRouter.
- [Today](lib/features/today/presentation/today_screen.dart) adapts to one or two columns. [Providers](lib/features/today/presentation/today_view_model.dart) expose a reactive plan for each calendar date.
- [Planner](lib/features/today/domain/plan.dart) defines the screen's storage operations. [LocalPlanner](lib/features/today/data/local_planner.dart) implements them with Drift.
- [Database](lib/data/database/app_database.dart) registers the habits, habit logs and tasks tables. [Storage](lib/platform/storage.dart) locates the private Android files directory or Windows local app data directory.

Run `flutter analyze` and `flutter test` after changes. If a table changes, update the migration strategy and regenerate bindings with `dart run build_runner build`.

Each installation keeps its own data. Habits support weekday schedules, weekly goals and streak freezes.

