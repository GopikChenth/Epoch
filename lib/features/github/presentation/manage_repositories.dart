import 'package:flutter/material.dart';
import '../data/repository_catalog.dart';

class ManageRepositories extends StatefulWidget {
  const ManageRepositories(
    this.repos,
    this.catalog,
    this.settings, {
    super.key,
  });
  final List<Repository> repos;
  final RepositoryCatalog catalog;
  final Tracking settings;
  @override
  State<ManageRepositories> createState() => _ManageState();
}

class _ManageState extends State<ManageRepositories> {
  String query = '';
  String? loading, error;
  Tracking get settings => widget.settings;
  Future<void> choose(Repository repo) async {
    setState(() {
      loading = repo.name;
      error = null;
    });
    try {
      final branches = await widget.catalog.branches(repo.name);
      if (!mounted) return;
      final branch = await showModalBottomSheet<String>(
        context: context,
        showDragHandle: true,
        useSafeArea: true,
        builder: (context) => ListView(
          shrinkWrap: true,
          children: [
            ListTile(
              title: Text('Follow default (${repo.branch})'),
              onTap: () => Navigator.pop(context, ''),
            ),
            for (final name in branches)
              ListTile(
                title: Text(name),
                selected: settings.branches[repo.name] == name,
                onTap: () => Navigator.pop(context, name),
              ),
          ],
        ),
      );
      if (branch != null) {
        if (branch.isEmpty) {
          settings.branches.remove(repo.name);
        } else {
          settings.branches[repo.name] = branch;
        }
      }
    } catch (_) {
      error = 'Could not load branches. Check Contents read access.';
    } finally {
      if (mounted) setState(() => loading = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtered = widget.repos.where((r) => r.name.contains(query)).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Repositories')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
              children: [
                Expanded(
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: filtered.length + 1,
                    itemBuilder: (context, i) {
                      if (i == 0) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: 8,
                          children: [
                            SwitchListTile(
                              title: const Text('Track all repositories'),
                              subtitle: const Text(
                                'Include new repositories on the next sync. Individual exclusions stay in effect.',
                              ),
                              value: settings.all,
                              onChanged: (v) =>
                                  setState(() => settings.all = v),
                            ),
                            SwitchListTile(
                              title: const Text('Include private repositories'),
                              subtitle: const Text(
                                'Saves authorized project details and commit messages locally.',
                              ),
                              value: settings.private,
                              onChanged: (v) =>
                                  setState(() => settings.private = v),
                            ),
                            const Text(
                              'Excluding a project stops account sync. Existing cards and history stay until you remove them. Use + for additional branches.',
                            ),
                            TextField(
                              decoration: const InputDecoration(
                                prefixIcon: Icon(Icons.search),
                                hintText: 'Find repository',
                              ),
                              onChanged: (v) => setState(
                                () => query = v.trim().toLowerCase(),
                              ),
                            ),
                            if (filtered.isEmpty)
                              const Text(
                                'No matching repositories. Check your GitHub access.',
                              ),
                          ],
                        );
                      }
                      final repo = filtered[i - 1];
                      final locked = repo.private && !settings.private;
                      final active = settings.accepts(repo);
                      void toggle() =>
                          setState(() => settings.select(repo.name, !active));
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Checkbox(
                          value: active,
                          onChanged: locked ? null : (_) => toggle(),
                        ),
                        title: Text(repo.name),
                        subtitle: Text(
                          locked
                              ? 'Private · disabled'
                              : '${repo.private ? "Private · " : ""}${settings.branches[repo.name] ?? repo.branch}',
                        ),
                        onTap: locked ? null : toggle,
                        trailing: loading == repo.name
                            ? const CircularProgressIndicator()
                            : IconButton(
                                tooltip: 'Choose branch',
                                icon: const Icon(Icons.account_tree_outlined),
                                onPressed: !active || loading != null
                                    ? null
                                    : () => choose(repo),
                              ),
                      );
                    },
                  ),
                ),
                if (error != null) Text(error!),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: FilledButton.icon(
                    icon: const Icon(Icons.sync),
                    onPressed: loading == null
                        ? () => Navigator.pop(context, true)
                        : null,
                    label: Text(
                      'Save and sync (${widget.repos.where(settings.accepts).length})',
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
