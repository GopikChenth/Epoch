import 'dart:convert';
import '../domain/commit_streak.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../data/database/app_database.dart';
import '../../today/presentation/today_view_model.dart';
import '../data/github.dart';
import '../../../shared/spacing.dart';
import '../../../shared/haptics.dart';

String _message(Object e) => e is FormatException
    ? e.message
    : 'Could not update the project. Check your connection and try again.';

Future<Project?> _load(
  BuildContext context,
  WidgetRef ref,
  String repo,
  String? author,
  String? branch,
  bool private,
) async {
  final tokens = ref.read(sessionTokensProvider);
  String? token = private ? tokens[repo] : null;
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
              'Use a fine-grained GitHub token with read-only Contents access to $repo. Epoch keeps it in memory for this session. Project details and streaks are saved locally.',
            ),
            TextField(
              obscureText: true,
              autocorrect: false,
              enableSuggestions: false,
              enableIMEPersonalizedLearning: false,
              decoration: const InputDecoration(labelText: 'GitHub token'),
              onChanged: (s) => value = s.trim(),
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
  try {
    final result = await ref.read(fetchProjectProvider)(
      repo,
      author,
      branch,
      token,
    );
    if (token != null && result.isPrivate) tokens[repo] = token;
    return result;
  } on FormatException {
    tokens.remove(repo);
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
      await db.into(db.projects).insertOnConflictUpdate(project);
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

class GitHubScreen extends ConsumerWidget {
  const GitHubScreen({super.key, required this.today});
  final DateTime today;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final projects = ref.watch(projectsProvider);
    return SafeArea(
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: ListView(
            padding: Spacing.page(MediaQuery.sizeOf(context).width >= 800),
            children: [
              Text(
                'GitHub',
                style: Theme.of(
                  context,
                ).textTheme.displaySmall?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              ...projects.when(
                loading: () => [const LinearProgressIndicator()],
                error: (_, _) => [const Text('Could not load saved projects.')],
                data: (items) => items.isEmpty
                    ? [
                        const Text(
                          'Tap + to track a GitHub repository or branch.',
                        ),
                      ]
                    : [
                        Text(
                          '${items.length} tracked ${items.length == 1 ? "branch" : "branches"}',
                        ),
                        const SizedBox(height: 24),
                        for (final p in items)
                          _ProjectCard(
                            p,
                            today,
                            key: ValueKey((p.repo, p.branch)),
                          ),
                      ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProjectCard extends ConsumerStatefulWidget {
  const _ProjectCard(this.project, this.today, {super.key});
  final DateTime today;
  final Project project;
  @override
  ConsumerState<_ProjectCard> createState() => _ProjectCardState();
}

class _ProjectCardState extends ConsumerState<_ProjectCard> {
  bool busy = false;
  String? error;
  Future<void> change(bool remove) async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final db = ref.read(databaseProvider);
      final p = widget.project;
      if (remove) {
        ref.read(sessionTokensProvider).remove(p.repo);
        await db.delete(db.projects).delete(p);
        AppHaptics.remove();
      } else {
        final updated = await _load(
          context,
          ref,
          p.repo,
          p.author,
          p.branch,
          p.isPrivate,
        );
        if (updated == null) return;
        await db.update(db.projects).replace(updated);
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
    return Card.filled(
      margin: const EdgeInsets.only(bottom: Spacing.compact),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: Spacing.related,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(p.repo, style: theme.textTheme.titleLarge),
                ),
                IconButton.filledTonal(
                  tooltip: 'Refresh ${p.repo} · ${p.branch}',
                  onPressed: busy ? null : () => change(false),
                  icon: const Icon(Icons.refresh_rounded),
                ),
                PopupMenuButton(
                  enabled: !busy,
                  onSelected: (_) => change(true),
                  itemBuilder: (_) => [
                    const PopupMenuItem(
                      value: 'remove',
                      child: Text('Stop tracking'),
                    ),
                  ],
                ),
              ],
            ),
            Text(
              '${p.isPrivate ? "Private · " : ""}${p.status} · ${p.branch}',
              style: theme.textTheme.labelLarge?.copyWith(
                color: theme.colorScheme.primary,
              ),
            ),
            if (p.commitDays == null)
              const Text('Refresh to load commit streaks')
            else
              _StreakPanel(p, widget.today),
            Text('${p.openItems} open issues and pull requests'),
            Text(
              'Last repo push · ${p.pushed == null ? "None" : dates.formatMediumDate(p.pushed!.toLocal())}',
            ),
            if (busy) const LinearProgressIndicator(),
            if (error != null)
              Text(error!, style: TextStyle(color: theme.colorScheme.error)),
            Text(
              'Checked ${dates.formatMediumDate(refreshed)} · ${TimeOfDay.fromDateTime(refreshed).format(context)}',
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }
}

class _StreakPanel extends StatelessWidget {
  const _StreakPanel(this.project, this.today);
  final Project project;
  final DateTime today;
  @override
  Widget build(BuildContext context) {
    final data = jsonDecode(project.commitDays!);
    final days = (data['days'] as List)
        .cast<String>()
        .map(DateTime.parse)
        .toSet();
    final streak = CommitStreak(days, today);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final dates = MaterialLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: Spacing.related,
      children: [
        Wrap(
          spacing: Spacing.related,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Icon(Icons.local_fire_department_rounded, color: colors.primary),
            Text(
              '${streak.current} day streak',
              style: theme.textTheme.titleMedium,
            ),
            Text('Best · ${streak.best} days'),
          ],
        ),
        Row(
          spacing: Spacing.compact,
          children: List.generate(7, (i) {
            final date = today.subtract(Duration(days: 6 - i));
            final active = days.contains(date);
            final label =
                '${dates.formatFullDate(date)} · ${active ? "Committed" : "No recorded commits"}';
            return Expanded(
              child: Tooltip(
                message: label,
                child: Container(
                  alignment: Alignment.center,
                  height: 36,
                  decoration: BoxDecoration(
                    color: active
                        ? colors.primary
                        : colors.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${date.day}',
                    style: TextStyle(
                      color: active
                          ? colors.onPrimary
                          : colors.onSurfaceVariant,
                      fontWeight: date == today ? FontWeight.bold : null,
                    ),
                  ),
                ),
              ),
            );
          }),
        ),
        Text(
          '${project.author == null ? "All contributors" : "@${project.author}"} · ${data["limited"] == true ? "Latest 500 commits" : "Commit days"}',
          style: theme.textTheme.labelMedium,
        ),
      ],
    );
  }
}
