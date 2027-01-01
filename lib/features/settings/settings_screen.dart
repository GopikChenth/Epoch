import 'dart:typed_data';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../shared/haptics.dart';
import '../github/data/github.dart';
import '../today/presentation/today_view_model.dart';
import 'backup.dart';
import 'preferences.dart';
import 'scheduled_backups.dart';
import 'windows_startup_tile.dart';
import '../github/data/github_sync.dart';
import '../../platform/reminders.dart';
import '../today/presentation/global_search.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});
  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  late bool scheduled = preferences.dailyBackups;
  bool working = false;
  void message(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> run(Future<void> Function() action) async {
    if (working) return;
    setState(() => working = true);
    try {
      await action();
    } on FormatException catch (e) {
      message(e.message);
    } catch (_) {
      message(
        'Could not complete this action. Check your device settings and try again.',
      );
    } finally {
      if (mounted) setState(() => working = false);
    }
  }

  Future<void> backup(bool restore) async {
    final db = ref.read(databaseProvider);
    const limit = 32 * 1024 * 1024;
    if (!restore) {
      final bytes = await (await EpochBackup.capture(db)).encodeAsync();
      if (bytes.length > limit) {
        message('The backup exceeds 32 MB.');
        return;
      }
      final saved = await FilePicker.saveFile(
        fileName:
            'Epoch-${DateTime.now().toIso8601String().substring(0, 10)}.json',
        bytes: bytes,
        mimeType: 'application/json',
      );
      if (saved != null) message('Backup saved.');
      return;
    }
    final files = await FilePicker.pickFiles(
      dialogTitle: 'Choose an Epoch backup',
    );
    if (files.isEmpty) return;
    final file = files.single;
    final bytes = BytesBuilder(copy: false);
    await for (final chunk in file.readAsByteStream()) {
      if (bytes.length + chunk.length > limit) {
        message('This file exceeds 32 MB.');
        return;
      }
      bytes.add(chunk);
    }
    final data = await EpochBackup.decodeAsync(bytes.takeBytes());
    await restoreBackup(data, file.name);
  }

  Future<void> restoreBackup(EpochBackup data, String name) async {
    final db = ref.read(databaseProvider);
    if (!mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Replace local data?'),
        scrollable: true,
        content: Text(
          'Restore ${data.habits.length} habits, ${data.logs.length} logs, ${data.tasks.length} tasks and ${data.projects.length} branches from $name? This replaces your planner and appearance settings. '
          '${data.sets == null ? "Gym history stays unchanged." : "Gym history will be replaced with ${data.sets!.length} sets."} '
          '${data.routines == null ? "Saved routines stay unchanged." : "This restores ${data.routines!.length} gym routines in place of your current routines."} '
          'Your app lock and GitHub credentials stay on this device.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Replace and restore'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    await data.replaceData(db);
    if (mounted) ref.invalidate(githubClientProvider);
    try {
      await data.applyDeviceSettings();
      message('Backup restored.');
    } catch (_) {
      message('Planner restored. Check your settings and reminder schedules.');
    }
  }

  Future<void> restoreScheduled() async {
    final files = await savedBackups(await backupFolder());
    if (!mounted) return;
    if (files.isEmpty) {
      message('No scheduled backups yet.');
      return;
    }
    final file = await showDialog<File>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Daily backups'),
        children: [
          for (final f in files)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, f),
              child: Text(f.uri.pathSegments.last),
            ),
        ],
      ),
    );
    if (file == null || !mounted) return;
    await restoreBackup(
      await EpochBackup.decodeAsync(await file.readAsBytes()),
      file.uri.pathSegments.last,
    );
  }

  Future<void> customColor() async {
    String value = preferences.accent.toRadixString(16).substring(2);
    final color = await showDialog<int>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, refresh) {
          final hex = value.trim().replaceFirst(RegExp('^#'), '');
          final argb = RegExp(r'^[a-fA-F0-9]{6}$').hasMatch(hex)
              ? int.parse('ff$hex', radix: 16)
              : null;
          return AlertDialog(
            title: const Text('Custom accent'),
            scrollable: true,
            content: TextFormField(
              initialValue: value,
              autofocus: true,
              maxLength: 7,
              onChanged: (v) => refresh(() => value = v),
              decoration: InputDecoration(
                labelText: 'Hex color',
                hintText: '#6750A4',
                suffixIcon: Icon(
                  Icons.circle,
                  color: argb == null ? null : Color(argb),
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: argb == null
                    ? null
                    : () => Navigator.pop(context, argb),
                child: const Text('Apply'),
              ),
            ],
          );
        },
      ),
    );
    if (color != null) {
      await preferences.customize(color: color, dynamicMode: false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: preferences,
    builder: (context, _) {
      final theme = Theme.of(context);
      Widget group(String label, List<Widget> children) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          Text(
            label,
            style: theme.textTheme.titleMedium?.copyWith(
              color: theme.colorScheme.primary,
              fontWeight: FontWeight.bold,
            ),
          ),
          Card.filled(
            margin: EdgeInsets.zero,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Column(children: children),
            ),
          ),
        ],
      );
      const accents = {
        0xff6750a4: 'Violet',
        0xff365cf5: 'Blue',
        0xff00796b: 'Teal',
        0xff568328: 'Green',
        0xffc35108: 'Orange',
        0xffba2761: 'Rose',
      };
      return SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 680),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 24, 16, 40),
              children: [
                Text(
                  'Settings',
                  style: theme.textTheme.displaySmall?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 24),
                group('Appearance', [
                  ListTile(
                    leading: const Icon(Icons.contrast_rounded),
                    title: const Text('Theme'),
                    trailing: DropdownButton<Appearance>(
                      value: preferences.mode,
                      underline: const SizedBox.shrink(),
                      onChanged: (v) => preferences.customize(appearance: v),
                      items: [
                        for (final mode in Appearance.values)
                          DropdownMenuItem(
                            value: mode,
                            child: Text(switch (mode) {
                              Appearance.system => 'System',
                              Appearance.light => 'Light',
                              Appearance.dark => 'Dark',
                              Appearance.amoled => 'AMOLED',
                            }),
                          ),
                      ],
                    ),
                  ),
                  SwitchListTile(
                    secondary: const Icon(Icons.palette_outlined),
                    title: const Text('Material You'),
                    subtitle: const Text('Use system colors when available.'),
                    value: preferences.dynamicColors,
                    onChanged: (v) => preferences.customize(dynamicMode: v),
                  ),
                  const Divider(indent: 16, endIndent: 16),
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Accent color', style: theme.textTheme.titleSmall),
                        const SizedBox(height: 8),
                        Wrap(
                          children: [
                            for (final entry in accents.entries)
                              IconButton(
                                tooltip: entry.value,
                                isSelected:
                                    !preferences.dynamicColors &&
                                    preferences.accent == entry.key,
                                onPressed: () => preferences.customize(
                                  color: entry.key,
                                  dynamicMode: false,
                                ),
                                icon: CircleAvatar(
                                  radius: 16,
                                  backgroundColor: Color(entry.key),
                                  child:
                                      !preferences.dynamicColors &&
                                          preferences.accent == entry.key
                                      ? const Icon(
                                          Icons.check,
                                          color: Colors.white,
                                          size: 20,
                                        )
                                      : null,
                                ),
                              ),
                            IconButton(
                              tooltip: 'Custom accent',
                              onPressed: customColor,
                              icon: Icon(
                                Icons.colorize_rounded,
                                color: Color(preferences.accent),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ]),
                const SizedBox(height: 20),
                group('Feedback', [
                  ListTile(
                    leading: const Icon(Icons.vibration_rounded),
                    title: const Text('Haptics'),
                    trailing: DropdownButton<HapticLevel>(
                      underline: const SizedBox.shrink(),
                      value: AppHaptics.level,
                      onChanged: (v) => preferences.customize(feedback: v),
                      items: [
                        for (final level in HapticLevel.values)
                          DropdownMenuItem(
                            value: level,
                            child: Text(switch (level) {
                              HapticLevel.off => 'Off',
                              HapticLevel.soft => 'Soft',
                              HapticLevel.standard => 'Standard',
                              HapticLevel.strong => 'Strong',
                            }),
                          ),
                      ],
                    ),
                  ),
                ]),
                const SizedBox(height: 20),
                if (Platform.isAndroid) ...[
                  group('Home screen widgets', [
                    SwitchListTile(
                      secondary: const Icon(Icons.widgets_outlined),
                      title: const Text('Use wallpaper colors'),
                      subtitle: const Text(
                        'Turn off to use your Epoch accent.',
                      ),
                      value: preferences.widgetWallpaper,
                      onChanged: preferences.setWidgetWallpaper,
                    ),
                    ListTile(
                      title: const Text('Add a widget'),
                      subtitle: Text(
                        preferences.lock
                            ? 'App lock hides widget content. Open Epoch to see your data.'
                            : 'Hold an empty spot on your home screen, tap Widgets, then choose Epoch. Choose a 2×1 summary or a 2×2 list or heatmap.',
                      ),
                    ),
                  ]),
                  const SizedBox(height: 20),
                ],
                if (Platform.isWindows) ...[
                  group('Windows', const [WindowsStartupTile()]),
                  const SizedBox(height: 20),
                ],
                group('Habit tracking', [
                  ListTile(
                    leading: const Icon(Icons.search),
                    title: const Text('Search Epoch'),
                    subtitle: const Text(
                      'Habits, tasks, projects and workouts',
                    ),
                    onTap: () => openSearch(context, ref),
                  ),
                  if (Platform.isAndroid)
                    ListTile(
                      leading: const Icon(Icons.music_note_outlined),
                      title: const Text('Reminder sound'),
                      subtitle: const Text(
                        'Choose Sound in Android’s reminder channel for tasks and habits.',
                      ),
                      onTap: () => run(Reminders.sound),
                    ),
                  SwitchListTile(
                    secondary: const Icon(Icons.fitness_center_rounded),
                    title: const Text('Advanced gym tracking'),
                    subtitle: const Text(
                      'Show a Gym card in Habits to log sets, reps and weight. Hiding it keeps your history.',
                    ),
                    value: preferences.advancedGym,
                    onChanged: working
                        ? null
                        : (v) => run(() => preferences.setAdvancedGym(v)),
                  ),
                ]),
                const SizedBox(height: 20),
                group('Privacy and data', [
                  SwitchListTile(
                    secondary: const Icon(Icons.backup_outlined),
                    title: const Text('Daily local backups'),
                    subtitle: Text(
                      'Keep 7 unencrypted JSON files in app storage, including private project details. ${Platform.isWindows ? "Runs while Epoch is open." : "Removed when you uninstall."}',
                    ),
                    value: scheduled,
                    onChanged: working
                        ? null
                        : (v) => run(() async {
                            await configureBackups(
                              v,
                              ref.read(databaseProvider),
                              githubWorker,
                            );
                            if (mounted) {
                              setState(() => scheduled = v);
                            }
                          }),
                  ),
                  ListTile(
                    leading: const Icon(Icons.history),
                    title: const Text('Restore daily backup'),
                    enabled: !working,
                    onTap: () => run(restoreScheduled),
                  ),
                  if (Platform.isAndroid || Platform.isWindows)
                    SwitchListTile(
                      secondary: const Icon(Icons.fingerprint),
                      title: const Text('Biometric app lock'),
                      subtitle: const Text(
                        'Require device authentication when opening or returning to Epoch.',
                      ),
                      value: preferences.lock,
                      onChanged: working
                          ? null
                          : (v) => run(() async {
                              if (await verifyOwner()) {
                                await preferences.setLock(v);
                              } else {
                                message(
                                  'Verification cancelled or unavailable. Check your device security settings.',
                                );
                              }
                            }),
                    ),
                  if (working) const LinearProgressIndicator(),
                  ListTile(
                    leading: const Icon(Icons.file_download_outlined),
                    title: const Text('Export JSON backup'),
                    subtitle: const Text(
                      'Unencrypted. Includes private project details and messages. Excludes credentials and app lock.',
                    ),
                    enabled: !working,
                    onTap: () => run(() => backup(false)),
                  ),
                  ListTile(
                    leading: const Icon(Icons.restore_rounded),
                    title: const Text('Restore backup'),
                    subtitle: const Text('Choose a trusted Epoch JSON file.'),
                    enabled: !working,
                    onTap: () => run(() => backup(true)),
                  ),
                ]),
              ],
            ),
          ),
        ),
      );
    },
  );
}
