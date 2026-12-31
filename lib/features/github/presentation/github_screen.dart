import 'dart:convert';
import 'package:drift/drift.dart' hide Column;
import 'dart:io';
import 'github_activity.dart';
import 'github_account.dart';
import '../data/github_sync.dart';
import '../domain/commit_streak.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../data/database/app_database.dart';
import '../../today/presentation/today_view_model.dart';
import '../data/github.dart';
import '../../../shared/spacing.dart';
import '../../../shared/haptics.dart';
import '../../../shared/undo.dart';
import '../../today/presentation/global_search.dart';
import '../../../shared/skeleton.dart';

String _message(Object e) => e is FormatException
    ? e.message
    : 'Could not update the project. Check your connection and try again.';

Future<Project?> _load(
  BuildContext context,
  WidgetRef ref,
  String repo,
  String? author,
  String? branch,
  bool private, {
  Project? previous,
}) async {
  final tokens = ref.read(sessionTokensProvider);
  String? token = private ? tokens[repo] : null;
  var accountAccess = false;
  final login = ref.read(loginProvider).value;
  if (Platform.isAndroid || login != null) {
    if (private && Platform.isAndroid) {
      token ??= await vault.read(key: 'private.$repo');
    }
    if (token == null &&
        (!private ||
            login != null && (await trackingFor(login))?.private == true)) {
      token = await accountToken();
      accountAccess = token != null;
    }
    if (!context.mounted) return null;
  }
  var remember = false;
  if (private && token == null) {
    var value = '';
    token = await showDialog<String>(
      context: context,
      builder: (dialog) => AlertDialog(
        scrollable: true,
        title: const Text('Private access'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: Spacing.section,
          children: [
            Text(
              'Use a fine-grained GitHub token with read-only Contents access to $repo. Project details and commit messages are saved locally.',
            ),
            TextField(
              obscureText: true,
              autocorrect: false,
              enableSuggestions: false,
              enableIMEPersonalizedLearning: false,
              decoration: const InputDecoration(labelText: 'GitHub token'),
              onChanged: (s) => value = s.trim(),
            ),
            if (Platform.isAndroid)
              StatefulBuilder(
                builder: (_, refresh) => CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Save securely for background sync'),
                  value: remember,
                  onChanged: (v) => refresh(() => remember = v == true),
                ),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, value),
            child: const Text('Connect'),
          ),
        ],
      ),
    );
    if (!context.mounted || token == null) return null;
    if (token.isEmpty) {
      throw const FormatException('Enter a GitHub token to connect.');
    }
  }
  if (previous != null) {
    ref.read(githubClientProvider).seed(previous);
  }
  try {
    final result = await ref.read(fetchProjectProvider)(
      repo,
      author,
      branch,
      token,
    );
    if (!accountAccess && token != null && result.isPrivate) {
      tokens[repo] = token;
      if (remember) await vault.write(key: 'private.$repo', value: token);
    }
    return result;
  } on FormatException catch (e) {
    if (!e.message.contains('rejected the token')) rethrow;
    tokens.remove(repo);
    if (Platform.isAndroid && private) await vault.delete(key: 'private.$repo');
    rethrow;
  }
}

class ProjectEditor extends ConsumerStatefulWidget {
  const ProjectEditor({super.key, required this.onClose});
  final VoidCallback onClose;
  @override
  ConsumerState<ProjectEditor> createState() => _ProjectEditorState();
}

class _ProjectEditorState extends ConsumerState<ProjectEditor> {
  String input = '';
  String username = '';
  String branch = '';
  bool private = false;
  String? error;
  bool busy = false;
  Future<void> add() async {
    final name = repositoryName(input);
    if (name == null) {
      setState(() => error = 'Enter owner/repo or a GitHub HTTPS or SSH link.');
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final db = ref.read(databaseProvider);
      final author = username.trim().replaceFirst(RegExp('^@'), '');
      final project = await _load(
        context,
        ref,
        name,
        author.isEmpty ? null : author,
        branch.trim().isEmpty ? null : branch.trim(),
        private,
      );
      if (project == null) {
        if (mounted) setState(() => busy = false);
        return;
      }
      if (!mounted || ModalRoute.of(context)?.isCurrent == false) return;
      await storeProject(db, project);
      AppHaptics.confirm();
      if (mounted) widget.onClose();
    } catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          error = _message(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    alignment: AlignmentDirectional.bottomEnd,
    insetPadding: Spacing.editorInsets,
    titlePadding: Spacing.titlePadding,
    contentPadding: Spacing.contentPadding,
    actionsPadding: Spacing.actionsPadding,
    scrollable: true,
    title: const Text('Add project'),
    content: SizedBox(
      width: 350,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: Spacing.section,
        children: [
          TextField(
            enabled: !busy,
            autocorrect: false,
            onChanged: (s) => input = s,
            decoration: InputDecoration(
              labelText: 'GitHub repository',
              hintText: 'owner/repo or GitHub clone link',
              errorText: error,
              errorMaxLines: 3,
            ),
          ),
          TextField(
            enabled: !busy,
            autocorrect: false,
            onChanged: (s) => branch = s,
            decoration: const InputDecoration(
              labelText: 'Branch (optional)',
              helperText: 'Leave blank for the default branch.',
            ),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Private repository'),
            value: private,
            onChanged: busy
                ? null
                : (v) {
                    AppHaptics.select();
                    setState(() => private = v);
                  },
          ),
          TextField(
            enabled: !busy,
            autocorrect: false,
            onChanged: (s) => username = s,
            decoration: const InputDecoration(
              labelText: 'GitHub username (optional)',
              helperText: 'Leave blank to count all contributors.',
              helperMaxLines: 2,
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(onPressed: widget.onClose, child: const Text('Cancel')),
      FilledButton(
        onPressed: busy ? null : add,
        child: Text(busy ? 'Checking…' : 'Track project'),
      ),
    ],
  );
}

class GitHubScreen extends ConsumerStatefulWidget {
  const GitHubScreen({super.key, required this.today});
  final DateTime today;
  @override
  ConsumerState<GitHubScreen> createState() => _GitHubScreenState();
}

class _GitHubScreenState extends ConsumerState<GitHubScreen>
    with AutomaticKeepAliveClientMixin {
  bool archived = false;
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final projects = ref.watch(projectsProvider);
    final padding = Spacing.page(MediaQuery.sizeOf(context).width >= 800);
    final title = Row(
      children: [
        Expanded(
          child: Text(
            archived ? 'Archive' : 'GitHub',
            style: Theme.of(
              context,
            ).textTheme.displaySmall?.copyWith(fontWeight: FontWeight.bold),
          ),
        ),
        const GlobalSearchButton(),
        IconButton(
          tooltip: archived ? 'Active projects' : 'Archived projects',
          onPressed: () => setState(() => archived = !archived),
          icon: Icon(
            archived ? Icons.arrow_back_rounded : Icons.inventory_2_outlined,
          ),
        ),
        IconButton.filledTonal(
          tooltip: 'GitHub settings',
          onPressed: () => showDialog<void>(
            context: context,
            builder: (_) => const GitHubAccount(),
          ),
          icon: const Icon(Icons.manage_accounts_outlined),
        ),
      ],
    );
    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: projects.when(
            loading: () => ListView(
              padding: padding,
              children: [
                title,
                const GitHubActivitySkeleton(),
                const SizedBox(height: 16),
                const GitHubProjectListSkeleton(),
              ],
            ),
            error: (_, _) => ListView(
              padding: padding,
              children: [
                title,
                const SizedBox(height: 8),
                const Text('Could not load saved projects.'),
              ],
            ),
            data: (all) {
              final items = all
                  .where((p) => (p.archived == true) == archived)
                  .toList();
              if (items.isEmpty) {
                return ListView(
                  padding: padding,
                  children: [
                    title,
                    if (!archived && ref.watch(loginProvider).value != null)
                      ActivityOverview(items, widget.today),
                    const SizedBox(height: 8),
                    Text(
                      archived
                          ? 'No archived projects.'
                          : 'Tap + to track a GitHub repository or branch.',
                    ),
                  ],
                );
              }
              return ListView.builder(
                padding: padding,
                itemCount: items.length + 1,
                itemBuilder: (context, index) {
                  if (index == 0) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          title,
                          const SizedBox(height: 8),
                          Text(
                            '${items.length} ${archived ? "archived" : "tracked"} ${items.length == 1 ? "branch" : "branches"}',
                          ),
                          if (!archived) ActivityOverview(items, widget.today),
                        ],
                      ),
                    );
                  }
                  final p = items[index - 1];
                  return _ProjectCard(
                    p,
                    widget.today,
                    key: ValueKey((p.repo, p.branch)),
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }
}

class _CommitSummary {
  factory _CommitSummary.parse(String raw, DateTime today) {
    final data = jsonDecode(raw) as Map<String, dynamic>;
    final days = (data['days'] as List)
        .cast<String>()
        .map(DateTime.parse)
        .toSet();
    var activeDays = 0;
    DateTime? lastCommit;
    for (final d in days) {
      if (d.isAfter(today)) continue;
      if (today.difference(d).inDays < 30) activeDays++;
      if (lastCommit == null || d.isAfter(lastCommit)) lastCommit = d;
    }
    return _CommitSummary._(
      streak: CommitStreak(days, today),
      limited: data['limited'] == true,
      activeDays: activeDays,
      lastCommit: lastCommit,
    );
  }

  const _CommitSummary._({
    required this.streak,
    required this.limited,
    required this.activeDays,
    required this.lastCommit,
  });

  final CommitStreak streak;
  final bool limited;
  final int activeDays;
  final DateTime? lastCommit;
}

class ProjectDetail extends ConsumerWidget {
  const ProjectDetail(this.project, this.today, {super.key});
  final Project project;
  final DateTime today;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref
        .watch(projectsProvider)
        .value
        ?.where((p) => p.repo == project.repo && p.branch == project.branch)
        .firstOrNull;
    return Scaffold(
      appBar: AppBar(title: const Text('Project')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (current == null)
            const Text('Project unavailable')
          else
            _ProjectCard(current, today, expanded: true),
        ],
      ),
    );
  }
}

class _ProjectCard extends ConsumerStatefulWidget {
  const _ProjectCard(
    this.project,
    this.today, {
    super.key,
    this.expanded = false,
  });
  final bool expanded;
  final DateTime today;
  final Project project;
  @override
  ConsumerState<_ProjectCard> createState() => _ProjectCardState();
}

class _ProjectCardState extends ConsumerState<_ProjectCard> {
  bool busy = false;
  String? error;
  _CommitSummary? _summary;

  @override
  void initState() {
    super.initState();
    _syncSummary();
  }

  @override
  void didUpdateWidget(covariant _ProjectCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.project.commitDays != widget.project.commitDays ||
        oldWidget.today != widget.today) {
      _syncSummary();
    }
  }

  void _syncSummary() {
    final raw = widget.project.commitDays;
    _summary = raw == null ? null : _CommitSummary.parse(raw, widget.today);
  }

  Future<void> change(bool remove) async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final db = ref.read(databaseProvider);
      final p = widget.project;
      if (remove) {
        final messenger = ScaffoldMessenger.of(context);
        String? original, excluded;
        ref.read(sessionTokensProvider).remove(p.repo);
        ref.read(githubClientProvider).evict(p.repo);
        final login = ref.read(loginProvider).value;
        if (login != null) {
          final settings = await trackingFor(login);
          if (settings != null &&
              (settings.branches[p.repo] ?? settings.defaults[p.repo]) ==
                  p.branch) {
            original = settings.encode();
            settings.select(p.repo, false);
            excluded = settings.encode();
            await vault.write(
              key: trackingKey(login),
              value: settings.encode(),
            );
          }
        }
        final link = await db.transaction(() async {
          final existing =
              await (db.select(db.codingLinks)..where(
                    (l) => l.repo.equals(p.repo) & l.branch.equals(p.branch),
                  ))
                  .getSingleOrNull();
          await db.delete(db.projects).delete(p);
          return existing;
        });
        if (Platform.isAndroid &&
            p.isPrivate &&
            (await (db.select(
              db.projects,
            )..where((t) => t.repo.equals(p.repo))).get()).isEmpty) {
          await vault.delete(key: 'private.${p.repo}');
        }
        AppHaptics.remove();
        showUndo(messenger, 'Stopped tracking ${p.repo}', () async {
          await db.transaction(() async {
            await db.into(db.projects).insert(p);
            if (link != null) await db.into(db.codingLinks).insert(link);
          });
          if (login != null &&
              original != null &&
              await vault.read(key: trackingKey(login)) == excluded) {
            await vault.write(key: trackingKey(login), value: original);
          }
        });
      } else {
        final updated = await _load(
          context,
          ref,
          p.repo,
          p.author,
          p.branch,
          p.isPrivate,
          previous: p,
        );
        if (updated == null) return;
        await storeProject(db, updated, previous: p);
        if (mounted) AppHaptics.confirm();
      }
    } catch (e) {
      if (mounted) setState(() => error = _message(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.project;
    final dates = MaterialLocalizations.of(context);
    final theme = Theme.of(context);
    final refreshed = p.refreshed.toLocal();
    final summary = _summary;
    final streak = summary?.streak;
    final colors = theme.colorScheme;
    final active = streak?.days.contains(widget.today) ?? false;
    final split = p.repo.indexOf('/') + 1;
    return Card.filled(
      color: colors.surfaceContainerLow,
      clipBehavior: Clip.antiAlias,
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ExpansionTile(
        initiallyExpanded: widget.expanded,
        key: PageStorageKey((p.repo, p.branch)),
        onExpansionChanged: (_) => AppHaptics.select(),
        shape: const Border(),
        collapsedShape: const Border(),
        tilePadding: const EdgeInsets.symmetric(horizontal: 12),
        childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        minTileHeight: 64,
        title: Row(
          spacing: 10,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: active
                    ? colors.primaryContainer
                    : colors.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                p.isPrivate ? Icons.lock_outline_rounded : Icons.code_rounded,
                size: 20,
                color: active
                    ? colors.onPrimaryContainer
                    : colors.onSurfaceVariant,
                semanticLabel: p.isPrivate ? 'Private' : 'Public',
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                spacing: 4,
                children: [
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: p.repo.substring(0, split),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                        TextSpan(
                          text: p.repo.substring(split),
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Row(
                    spacing: 4,
                    children: [
                      Icon(
                        Icons.account_tree_outlined,
                        size: 14,
                        color: colors.onSurfaceVariant,
                      ),
                      Expanded(
                        child: Text(
                          p.branch,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ),
                      if (streak != null)
                        Semantics(
                          label:
                              'Past seven days, ${streak.current} day streak',
                          child: Row(
                            spacing: 2,
                            children: [
                              for (var i = 6; i >= 0; i--)
                                Container(
                                  width: 6,
                                  height: 10,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(3),
                                    color:
                                        streak.days.contains(
                                          widget.today.subtract(
                                            Duration(days: i),
                                          ),
                                        )
                                        ? colors.primary
                                        : colors.onSurface.withValues(
                                            alpha: .16,
                                          ),
                                  ),
                                ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            if (streak != null && streak.current > 0)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.local_fire_department_rounded,
                    size: 18,
                    color: colors.primary,
                  ),
                  Text('${streak.current}', style: theme.textTheme.labelLarge),
                ],
              ),
          ],
        ),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${p.isPrivate ? "Private" : "Public"} · ${p.status}',
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: colors.primary,
                  ),
                ),
              ),
              if (p.archived != true)
                IconButton.filledTonal(
                  tooltip: 'Refresh ${p.repo} · ${p.branch}',
                  onPressed: busy ? null : () => change(false),
                  icon: const Icon(Icons.refresh_rounded),
                ),
              PopupMenuButton<String>(
                enabled: !busy,
                onSelected: (action) async {
                  if (action == 'remove') {
                    await change(true);
                    return;
                  }
                  final db = ref.read(databaseProvider);
                  final archive = p.archived != true;
                  final messenger = ScaffoldMessenger.of(context);
                  try {
                    await setProjectArchived(db, p, archive);
                    showUndo(
                      messenger,
                      archive ? 'Project archived' : 'Project restored',
                      () => setProjectArchived(db, p, !archive),
                    );
                  } catch (_) {
                    if (mounted) {
                      setState(() => error = 'Could not update archive.');
                    }
                  }
                },
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: 'archive',
                    child: Text(
                      p.archived == true
                          ? 'Restore project'
                          : 'Archive project',
                    ),
                  ),
                  const PopupMenuItem(
                    value: 'remove',
                    child: Text('Stop tracking'),
                  ),
                ],
              ),
            ],
          ),
          if (busy) const LinearProgressIndicator(),
          if (error != null)
            Text(error!, style: TextStyle(color: colors.error)),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                '${p.repo} · ${p.branch}',
                style: theme.textTheme.labelMedium,
              ),
            ),
          ),
          if (summary == null)
            const Text('Refresh to load commit streaks')
          else
            _StreakPanel(p, summary),
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 12, 4, 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 8,
              children: [
                Row(
                  spacing: 8,
                  children: [
                    Icon(
                      Icons.adjust_rounded,
                      size: 18,
                      color: colors.onSurfaceVariant,
                    ),
                    Expanded(
                      child: Text(
                        '${p.openItems} open issues and pull requests',
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
                Row(
                  spacing: 8,
                  children: [
                    Icon(
                      Icons.cloud_upload_outlined,
                      size: 18,
                      color: colors.onSurfaceVariant,
                    ),
                    Expanded(
                      child: Text(
                        'Last push · ${p.pushed == null ? "None" : dates.formatMediumDate(p.pushed!.toLocal())}',
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                  ],
                ),
                BranchDetails(p, widget.today),
                Text(
                  'Checked ${dates.formatMediumDate(refreshed)} · ${TimeOfDay.fromDateTime(refreshed).format(context)}',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StreakPanel extends StatelessWidget {
  const _StreakPanel(this.project, this.summary);
  final Project project;
  final _CommitSummary summary;
  @override
  Widget build(BuildContext context) {
    final streak = summary.streak;
    final today = streak.today;
    final days = streak.days;
    final activeDays = summary.activeDays;
    final lastCommit = summary.lastCommit;
    final limited = summary.limited;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dates = MaterialLocalizations.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 12,
        children: [
          Wrap(
            spacing: 16,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(
                '${streak.current} day streak',
                style: theme.textTheme.titleMedium?.copyWith(
                  color: colors.primary,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Text(
                'Best · ${streak.best} days',
                style: theme.textTheme.labelMedium,
              ),
            ],
          ),
          Row(
            spacing: 4,
            children: List.generate(7, (i) {
              final date = today.subtract(Duration(days: 6 - i));
              final active = days.contains(date);
              return Expanded(
                child: Tooltip(
                  message:
                      '${dates.formatFullDate(date)} · ${active ? "Committed" : "No recorded commits"}',
                  child: Column(
                    spacing: 4,
                    children: [
                      Text(
                        dates.narrowWeekdays[date.weekday % 7],
                        style: theme.textTheme.labelSmall,
                      ),
                      Container(
                        height: 32,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: active
                              ? colors.primary
                              : colors.surfaceContainerLow,
                          borderRadius: BorderRadius.circular(10),
                          border: date == today
                              ? Border.all(color: colors.primary)
                              : null,
                        ),
                        child: FittedBox(
                          child: Text(
                            '${date.day}',
                            style: theme.textTheme.labelLarge?.copyWith(
                              color: active
                                  ? colors.onPrimary
                                  : colors.onSurface,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 6,
            children: [
              Text(
                '$activeDays active ${activeDays == 1 ? "day" : "days"} in the last 30 days',
                style: theme.textTheme.labelMedium,
              ),
              LinearProgressIndicator(
                value: activeDays / 30,
                minHeight: 6,
                borderRadius: BorderRadius.circular(4),
                backgroundColor: colors.onSurface.withValues(alpha: .12),
              ),
            ],
          ),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: [
              Text(
                '${project.author == null ? "All contributors" : "@${project.author}"} · ${limited ? "Latest 500 commits" : "Commit days"}',
                style: theme.textTheme.labelSmall,
              ),
              Text(
                'Last commit · ${lastCommit == null ? "None" : dates.formatMediumDate(lastCommit)}',
                style: theme.textTheme.labelSmall,
              ),
            ],
          ),
        ],
      ),
    );
  }
}
