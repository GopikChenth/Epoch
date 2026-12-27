import 'dart:convert';
import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../data/database/app_database.dart';
import '../../today/presentation/today_view_model.dart';
import '../domain/commit_streak.dart';

final projectsProvider = StreamProvider((ref) {
  final db = ref.watch(databaseProvider);
  return db.select(db.projects).watch();
});
final fetchProjectProvider = Provider((ref) => fetchProject);
final sessionTokensProvider = Provider((ref) => <String, String>{});

String? repositoryName(String input) {
  final match = RegExp(
    r'^(?:https://github\.com/|git@github\.com:|ssh://git@github\.com/)?'
    r'([a-z0-9-]+/[a-z0-9_.-]+)/?$',
    caseSensitive: false,
  ).firstMatch(input.trim());
  final repo = match?[1]?.toLowerCase().replaceFirst(RegExp(r'\.git$'), '');
  if (repo == null || {'', '.', '..'}.contains(repo.split('/').last)) {
    return null;
  }
  return repo;
}

Future<Project> fetchProject(
  String repo,
  String? author,
  String? branch,
  String? token,
) async {
  final client = HttpClient()..userAgent = 'Epoch-Planner';
  try {
    return await (() async {
      Future<dynamic> read(Uri url) async {
        final request = await client.getUrl(url);
        request.followRedirects = false;
        if (token != null) {
          request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
        }
        final response = await request.close();
        if (response.statusCode == 401) {
          throw const FormatException(
            'GitHub rejected the token. Check its expiry and try again.',
          );
        }
        if (response.statusCode == 422) {
          throw const FormatException('Check the branch name and username.');
        }
        if (response.statusCode == 409 && url.path.endsWith('/commits')) {
          await response.drain<void>();
          return [];
        }
        if (response.statusCode == 404) {
          throw const FormatException(
            'Check the repository, branch and private access permissions.',
          );
        }
        if ([403, 429].contains(response.statusCode)) {
          throw const FormatException(
            'Check read access or try again after the GitHub rate limit resets.',
          );
        }
        if (response.statusCode != 200) {
          throw const HttpException('GitHub unavailable');
        }
        return jsonDecode(await utf8.decoder.bind(response).join());
      }

      final data = await read(Uri.https('api.github.com', '/repos/$repo'));
      final String selectedBranch = branch ?? data['default_branch'];
      final days = <DateTime>{};
      var count = 0;
      for (var page = 1; page <= 5; page++) {
        final List commits = await read(
          Uri.https('api.github.com', '/repos/$repo/commits', {
            'sha': selectedBranch,
            'author': ?author,
            'page': '$page',
            'per_page': '100',
          }),
        );
        count += commits.length;
        for (final entry in commits) {
          days.add(CommitStreak.localDay(entry['commit']['author']['date']));
        }
        if (commits.length < 100) break;
      }
      return Project(
        author: author,
        commitDays: jsonEncode({
          'days': days.map((d) => d.toIso8601String()).toList(),
          'limited': count == 500,
        }),
        repo: repo,
        branch: selectedBranch,
        isPrivate: data['private'] == true,
        status: data['archived'] == true
            ? 'Archived'
            : data['disabled'] == true
            ? 'Disabled'
            : 'Active',
        openItems: data['open_issues_count'],
        pushed: DateTime.tryParse(data['pushed_at'] ?? ''),
        refreshed: DateTime.now(),
      );
    })().timeout(const Duration(seconds: 30));
  } finally {
    client.close(force: true);
  }
}
