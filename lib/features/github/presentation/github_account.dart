import 'dart:io';
import 'dart:convert';
import '../../today/presentation/today_view_model.dart';
import '../data/repository_catalog.dart';
import 'manage_repositories.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import '../data/github.dart';
import '../data/github_auth.dart';
import '../data/github_sync.dart';
import '../data/contribution_calendar.dart';
import '../../../platform/home_widgets.dart';

class GitHubAccount extends ConsumerStatefulWidget {
  const GitHubAccount({super.key});
  @override
  ConsumerState<GitHubAccount> createState() => _AccountState();
}

class _AccountState extends ConsumerState<GitHubAccount> {
  final id = TextEditingController(
    text: const String.fromEnvironment('GITHUB_CLIENT_ID'),
  );
  DeviceLogin? session;
  final personal = TextEditingController();
  bool manual = const String.fromEnvironment('GITHUB_CLIENT_ID').isEmpty;
  bool includePrivate = false;
  String? status;
  String? code, error;
  bool saving = false;
  @override
  void initState() {
    super.initState();
    if (id.text.isEmpty) {
      vault.read(key: 'github.client').then((value) {
        if (mounted && value != null && id.text.isEmpty) id.text = value;
      });
    }
  }

  @override
  void dispose() {
    session?.close();
    id.dispose();
    personal.dispose();
    super.dispose();
  }

  Future<void> run(Future<void> Function() action) async {
    setState(() {
      saving = true;
      error = null;
      status = null;
    });
    try {
      await action();
    } catch (e) {
      if (mounted) {
        setState(
          () => error = e is FormatException
              ? e.message
              : 'Could not update GitHub. Check your connection and try again.',
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          saving = false;
          code = null;
        });
      }
    }
  }

  Future<void> synchronize(String login, {bool manage = false}) async {
    final token = await accountToken();
    if (token == null) throw const FormatException('Sign in again.');
    final catalog = RepositoryCatalog(token);
    try {
      final settings =
          await trackingFor(login) ?? Tracking(private: includePrivate);
      final repos = await catalog.repositories();
      if (!mounted) return;
      if (manage) {
        final save = await Navigator.of(context).push<bool>(
          MaterialPageRoute(
            builder: (_) => ManageRepositories(repos, catalog, settings),
          ),
        );
        if (save != true || !mounted) return;
      }
      settings.rememberDefaults(repos);
      final config = settings.encode();
      await vault.write(key: trackingKey(login), value: config);
      if (!mounted) return;
      ref.invalidate(calendarProvider);
      setState(
        () => status =
            'Syncing ${repos.where(settings.accepts).length} of ${repos.length} repositories…',
      );
      final result = await importRepositories(
        ref.read(databaseProvider),
        ref.read(githubClientProvider),
        repos,
        settings,
        login,
        token,
        keepGoing: () async =>
            await vault.read(key: 'github.login') == login &&
            await vault.read(key: trackingKey(login)) == config,
      );
      if (mounted) {
        setState(
          () => status =
              '${result.synced} synced · ${repos.length} accessible${result.failed == 0 ? "" : " · ${result.failed} failed. Check branch access."}',
        );
      }
    } finally {
      catalog.close();
    }
  }

  Future<void> signIn() async {
    final key = id.text.trim();
    if (!manual && key.isEmpty) {
      throw const FormatException('Enter the public GitHub App client ID.');
    }
    final auth = session = DeviceLogin();
    try {
      final token = personal.text.trim();
      if (manual && token.isEmpty) {
        throw const FormatException('Enter a read-only GitHub token.');
      }
      final result = manual
          ? (
              login: await auth
                  .verify(token)
                  .timeout(const Duration(seconds: 20)),
              credentials: <String, dynamic>{'access': token},
            )
          : await auth.connect(key, (c) {
              if (mounted) setState(() => code = c);
            });
      if (!mounted) return;
      personal.clear();
      if (!manual) await vault.write(key: 'github.client', value: key);
      await vault.write(
        key: credentialsKey,
        value: jsonEncode(result.credentials),
      );
      await vault.delete(key: 'github.token');
      final settings = await trackingFor(result.login) ?? Tracking();
      settings.private = includePrivate;
      await vault.write(
        key: trackingKey(result.login),
        value: settings.encode(),
      );
      await vault.write(key: 'github.login', value: result.login);
      HomeWidgets.calendar(null);
      if (!mounted) return;
      ref.invalidate(loginProvider);
      setState(() => code = null);
      await synchronize(result.login);
    } finally {
      auth.close();
    }
  }

  Future<void> disconnect() async {
    HomeWidgets.calendar(null);
    if (Platform.isAndroid) await setSync(false);
    final keysToDelete = (await vault.readAll()).keys.where(
      (key) =>
          key.startsWith('private.') ||
          key.startsWith('calendar.') ||
          key == credentialsKey ||
          key == 'github.token' ||
          key == 'github.login',
    );
    await Future.wait([
      for (final key in keysToDelete) vault.delete(key: key),
    ]);
    if (!mounted) return;
    ref.read(sessionTokensProvider).clear();
    ref.invalidate(githubClientProvider);
    ref.invalidate(calendarProvider);
    ref.invalidate(loginProvider);
    ref.invalidate(syncProvider);
  }

  @override
  Widget build(BuildContext context) {
    final login = ref.watch(loginProvider).value;
    return AlertDialog(
      scrollable: true,
      title: const Text('GitHub settings'),
      content: SizedBox(
        width: 360,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          spacing: 12,
          children: [
            if (login != null) ...[
              Text('Signed in as @$login'),
              FilledButton.icon(
                onPressed: saving ? null : () => run(() => synchronize(login)),
                icon: const Icon(Icons.sync),
                label: const Text('Sync repositories'),
              ),
              OutlinedButton(
                onPressed: saving
                    ? null
                    : () => run(() => synchronize(login, manage: true)),
                child: const Text('Manage repositories'),
              ),
            ] else if (code == null) ...[
              SegmentedButton<bool>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: true, label: Text('Token')),
                  ButtonSegment(value: false, label: Text('GitHub App')),
                ],
                selected: {manual},
                onSelectionChanged: saving
                    ? null
                    : (v) => setState(() => manual = v.single),
              ),
              if (manual) ...[
                TextField(
                  controller: personal,
                  enabled: !saving,
                  obscureText: true,
                  autocorrect: false,
                  enableSuggestions: false,
                  enableIMEPersonalizedLearning: false,
                  decoration: const InputDecoration(
                    labelText: 'Fine-grained token',
                    helperText:
                        'Choose all or selected repositories and grant read-only Contents access.',
                    helperMaxLines: 4,
                  ),
                ),
                TextButton(
                  onPressed: () => launchUrl(
                    Uri.https(
                      'github.com',
                      '/settings/personal-access-tokens/new',
                    ),
                    mode: LaunchMode.externalApplication,
                  ),
                  child: const Text('Create a token on GitHub'),
                ),
              ] else ...[
                TextField(
                  controller: id,
                  enabled: !saving,
                  decoration: const InputDecoration(
                    labelText: 'GitHub App client ID',
                    helperText:
                        'Install the app with read-only Contents access and enable device flow. Never enter a client secret.',
                    helperMaxLines: 4,
                  ),
                ),
                TextButton(
                  onPressed: () => launchUrl(
                    Uri.https('github.com', '/settings/apps/new'),
                    mode: LaunchMode.externalApplication,
                  ),
                  child: const Text('Register a GitHub App'),
                ),
              ],
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Include private repositories'),
                value: includePrivate,
                onChanged: saving
                    ? null
                    : (v) => setState(() => includePrivate = v),
              ),
              const Text(
                'Signing in syncs accessible repositories and saves commit messages locally. You can exclude projects after sign-in.',
              ),
              FilledButton(
                onPressed: saving ? null : () => run(signIn),
                child: Text(
                  manual ? 'Connect and sync' : 'Sign in with GitHub',
                ),
              ),
            ] else ...[
              const Text(
                'Enter this code at github.com/login/device and return to Epoch.',
              ),
              SelectableText(
                code!,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              FilledButton(
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: code!));
                  await launchUrl(
                    Uri.https('github.com', '/login/device'),
                    mode: LaunchMode.externalApplication,
                  );
                },
                child: const Text('Copy code and open GitHub'),
              ),
            ],
            if (saving) const LinearProgressIndicator(),
            if (status != null) Text(status!),
            if (Platform.isAndroid)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Hourly sync'),
                subtitle: const Text(
                  'Discover new projects and refresh tracked branches when online.',
                ),
                value: ref.watch(syncProvider).value ?? false,
                onChanged: saving
                    ? null
                    : (v) => run(() async {
                        await setSync(v);
                        if (mounted) ref.invalidate(syncProvider);
                      }),
              ),
            const Text(
              'Disconnect clears saved credentials and stops sync. Cached project details stay on this device.',
            ),
            TextButton(
              onPressed: saving ? null : () => run(disconnect),
              child: const Text('Disconnect and clear tokens'),
            ),
            if (error != null)
              Text(
                error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Close'),
        ),
      ],
    );
  }
}
