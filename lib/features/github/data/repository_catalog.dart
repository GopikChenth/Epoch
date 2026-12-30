import 'dart:convert';
import 'dart:io';
import 'github.dart';

typedef Repository = ({String name, String branch, bool private});

class Tracking {
  Tracking({
    this.all = true,
    this.private = false,
    Set<String>? excluded,
    Set<String>? included,
    Map<String, String>? branches,
    Map<String, String>? defaults,
  }) : excluded = excluded ?? {},
       defaults = defaults ?? {},
       included = included ?? {},
       branches = branches ?? {};
  bool all, private;
  final Set<String> excluded, included;
  final Map<String, String> branches;
  final Map<String, String> defaults;
  void rememberDefaults(List<Repository> repos) {
    for (final repo in repos.where(accepts)) {
      defaults[repo.name] = repo.branch;
    }
  }

  bool enabled(String name) =>
      (all && !excluded.contains(name)) || included.contains(name);
  bool accepts(Repository repo) =>
      enabled(repo.name) && (!repo.private || private);
  void select(String name, bool value) {
    if (value) {
      excluded.remove(name);
      included.add(name);
    } else {
      included.remove(name);
      excluded.add(name);
    }
  }

  String encode() => jsonEncode({
    'all': all,
    'private': private,
    'excluded': excluded.toList(),
    'included': included.toList(),
    'branches': branches,
    'defaults': defaults,
  });
  factory Tracking.decode(String source) {
    final data = jsonDecode(source);
    return Tracking(
      all: data['all'],
      private: data['private'],
      excluded: Set<String>.from(data['excluded']),
      included: Set<String>.from(data['included']),
      branches: Map<String, String>.from(data['branches']),
      defaults: Map<String, String>.from(data['defaults'] ?? {}),
    );
  }
}

class RepositoryCatalog {
  RepositoryCatalog(this.token, {this.base});
  final String token;
  final Uri? base;
  final _client = HttpClient()..userAgent = 'Epoch-Planner';
  void close() => _client.close(force: true);

  Future<List> _page(String path, int page, Map<String, String> query) async {
    final uri = (base ?? Uri.https('api.github.com')).replace(
      path: path,
      queryParameters: {
        ...query,
        'per_page': '100',
        'page': '$page',
        if (path == '/user/repos') 'sort': 'full_name',
      },
    );
    final request = await _client.getUrl(uri);
    request.followRedirects = false;
    request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
    final response = await request.close();
    if (response.statusCode == 409 && path.endsWith('/commits')) {
      await response.drain<void>();
      return [];
    }
    if (response.statusCode != 200) {
      await response.drain<void>();
      throw FormatException(switch (response.statusCode) {
        401 => 'GitHub authorization expired. Disconnect and sign in again.',
        403 || 429 =>
          'Check GitHub read permissions or retry after the rate limit resets.',
        _ =>
          'Could not list repositories or branches. Check your GitHub App installation and access.',
      });
    }
    return jsonDecode(await utf8.decoder.bind(response).join()) as List;
  }

  Stream<Map<String, dynamic>> _rows(
    String path, [
    Map<String, String> query = const {},
  ]) async* {
    for (var page = 1; ; page++) {
      final items = await _page(
        path,
        page,
        query,
      ).timeout(const Duration(seconds: 30));
      yield* Stream.fromIterable(items.cast<Map<String, dynamic>>());
      if (items.length < 100) break;
    }
  }

  Stream<Map<String, dynamic>> commits(
    String repo,
    String branch,
    String login,
    DateTime since,
  ) => _rows('/repos/$repo/commits', {
    'sha': branch,
    'author': login,
    'since': since.toUtc().toIso8601String(),
  });

  Future<List<Repository>> repositories() async {
    final result = <String, Repository>{};
    await for (final item in _rows('/user/repos')) {
      final name = repositoryName(item['full_name']);
      if (name == null || item['disabled'] == true) continue;
      result[name] = (
        name: name,
        branch: (item['default_branch'] ?? 'main') as String,
        private: item['private'] != false,
      );
    }
    return result.values.toList();
  }

  Future<List<String>> branches(String repo) => _rows(
    '/repos/$repo/branches',
  ).map((item) => item['name'] as String).toList();
}
