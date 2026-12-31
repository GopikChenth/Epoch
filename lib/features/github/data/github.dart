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
final githubClientProvider = Provider((ref) {
  final client = GitHubClient();
  ref.onDispose(client.close);
  return client;
});
final fetchProjectProvider =
    Provider<
      Future<Project> Function(
        String repo,
        String? author,
        String? branch,
        String? token,
      )
    >((ref) => ref.watch(githubClientProvider).fetch);
final sessionTokensProvider = Provider((ref) => <String, String>{});

final _repoPattern = RegExp(
  r'^(?:https://github\.com/|git@github\.com:|ssh://git@github\.com/)?'
  r'([a-z0-9-]+/[a-z0-9_.-]+)/?$',
  caseSensitive: false,
);
final _gitSuffixPattern = RegExp(r'\.git$');

String? repositoryName(String input) {
  final match = _repoPattern.firstMatch(input.trim());
  final repo = match?[1]?.toLowerCase().replaceFirst(_gitSuffixPattern, '');
  if (repo == null || {'', '.', '..'}.contains(repo.split('/').last)) {
    return null;
  }
  return repo;
}

class _CachedEntry {
  _CachedEntry({this.etag, this.data, this.token});
  final String? etag;
  final dynamic data;
  final String? token;
}

class _CachedCommits {
  _CachedCommits({
    required this.days,
    required this.limited,
    required this.author,
    required this.pushed,
    required this.raw,
  });
  final Set<DateTime> days;
  final bool limited;
  final String? author;
  final DateTime? pushed;
  final Map<String, dynamic> raw;
}

class _HttpResult {
  const _HttpResult({this.data, this.etag, this.notModified = false});
  final dynamic data;
  final String? etag;
  final bool notModified;
}

final jsonUtf8Decoder = json.fuse(utf8).decoder;

class GitHubClient {
  GitHubClient({HttpClient Function()? clientFactory, this.baseUri})
    : _clientFactory = clientFactory ?? _defaultClient;

  static HttpClient _defaultClient() =>
      HttpClient()..userAgent = 'Epoch-Planner';

  final HttpClient Function() _clientFactory;
  final Uri? baseUri;
  HttpClient? _client;
  final _responses = <String, _CachedEntry>{};
  final _projects = <(String, String), Project>{};

  HttpClient get _http => _client ??= _clientFactory();

  Uri _endpoint(String path, [Map<String, String>? query]) {
    final base = baseUri;
    if (base == null) return Uri.https('api.github.com', path, query);
    return base.replace(path: path, queryParameters: query);
  }

  /// Seeds the in-memory cache with a persisted project so refreshes can skip
  /// unchanged commit histories even after an app restart.
  void seed(Project project) {
    _projects.putIfAbsent((project.repo, project.branch), () => project);
  }

  void evict(String repo) {
    final prefix = '/repos/$repo';
    _responses.removeWhere((key, _) {
      final path = Uri.parse(key).path;
      return path == prefix || path.startsWith('$prefix/');
    });
    _projects.removeWhere((key, _) => key.$1 == repo);
  }

  void close() {
    _client?.close(force: true);
    _client = null;
    _responses.clear();
    _projects.clear();
  }

  Future<Project> fetch(
    String repo,
    String? author,
    String? branch,
    String? token,
  ) async {
    Future<_HttpResult> read(Uri url, {bool useCache = true}) async {
      final cacheKey = url.toString();
      final cached = useCache ? _responses[cacheKey] : null;
      final canSendEtag = cached?.etag != null && cached?.token == token;
      final request = await _http.getUrl(url);
      request.followRedirects = false;
      if (token != null) {
        request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
      }
      if (canSendEtag) {
        request.headers.set(HttpHeaders.ifNoneMatchHeader, cached!.etag!);
      }
      final response = await request.close();
      if (response.statusCode == 304 && canSendEtag) {
        await response.drain<void>();
        return _HttpResult(
          data: cached!.data,
          etag: cached.etag,
          notModified: true,
        );
      }
      if (response.statusCode == 401) {
        await response.drain<void>();
        evict(repo);
        throw const FormatException(
          'GitHub rejected the token. Check its expiry and try again.',
        );
      }
      if (response.statusCode == 422) {
        await response.drain<void>();
        throw const FormatException('Check the branch name and username.');
      }
      if (response.statusCode == 409 && url.path.endsWith('/commits')) {
        await response.drain<void>();
        return const _HttpResult(data: []);
      }
      if (response.statusCode == 404) {
        await response.drain<void>();
        evict(repo);
        throw const FormatException(
          'Check the repository, branch and private access permissions.',
        );
      }
      if ([403, 429].contains(response.statusCode)) {
        await response.drain<void>();
        if (response.statusCode == 403) evict(repo);
        throw const FormatException(
          'Check read access or try again after the GitHub rate limit resets.',
        );
      }
      if (response.statusCode != 200) {
        await response.drain<void>();
        throw const HttpException('GitHub unavailable');
      }
      final body = await jsonUtf8Decoder.bind(response).single;
      final etag = response.headers.value(HttpHeaders.etagHeader);
      if (useCache && etag != null) {
        _responses[cacheKey] = _CachedEntry(
          etag: etag,
          data: body,
          token: token,
        );
      }
      return _HttpResult(data: body, etag: etag);
    }

    Uri commitsUri(String selectedBranch, int page, {String? since}) =>
        _endpoint('/repos/$repo/commits', {
          'sha': selectedBranch,
          'author': ?author,
          'since': ?since,
          'page': '$page',
          'per_page': '100',
        });

    _CachedCommits? parsePrevious(Project? prev) {
      if (prev == null || prev.commitDays == null || prev.author != author) {
        return null;
      }
      final map = jsonDecode(prev.commitDays!) as Map<String, dynamic>;
      if (!map.containsKey('recent')) return null;
      final days = (map['days'] as List)
          .cast<String>()
          .map(DateTime.parse)
          .toSet();
      return _CachedCommits(
        days: days,
        limited: map['limited'] == true,
        author: prev.author,
        pushed: prev.pushed,
        raw: map,
      );
    }

    return await (() async {
      final previous = branch == null ? null : _projects[(repo, branch)];
      final prevCommits = parsePrevious(previous);

      // When adding a known branch with no cached state, fetch repo metadata
      // and the first page of commits in parallel to save a round-trip.
      _HttpResult? prefetchedCommits;
      final _HttpResult repoResult;
      if (branch != null && prevCommits == null) {
        final results = await Future.wait([
          read(_endpoint('/repos/$repo')),
          read(commitsUri(branch, 1)),
        ]);
        repoResult = results[0];
        prefetchedCommits = results[1];
      } else {
        repoResult = await read(_endpoint('/repos/$repo'));
      }

      final data = repoResult.data as Map<String, dynamic>;
      final String selectedBranch = branch ?? data['default_branch'];
      final pushed = DateTime.tryParse(data['pushed_at'] ?? '');
      final activePrevious = previous ?? _projects[(repo, selectedBranch)];
      final activePrevCommits = prevCommits ?? parsePrevious(activePrevious);

      final unchanged =
          activePrevCommits != null &&
          ((repoResult.notModified && activePrevCommits.pushed == pushed) ||
              (pushed != null && activePrevCommits.pushed == pushed));

      final String commitDays;
      if (unchanged) {
        commitDays = activePrevious!.commitDays!;
      } else {
        final previousData = activePrevCommits?.raw;
        final recent = <String, Map<String, dynamic>>{
          for (final row in previousData?['recent'] ?? [])
            row['sha']: Map<String, dynamic>.from(row),
        };
        final contributors = <String, Set<String>>{
          for (final entry
              in (previousData?['contributors'] as Map? ?? {}).entries)
            entry.key: Set<String>.from(entry.value),
        };

        // Use a 2-day buffer on incremental fetches to absorb timezone skew
        // and differences between committer date (`since`) and author date.
        DateTime? latest;
        if (activePrevCommits != null && activePrevCommits.days.isNotEmpty) {
          for (final d in activePrevCommits.days) {
            if (latest == null || d.isAfter(latest)) latest = d;
          }
        }
        final since = latest
            ?.subtract(const Duration(days: 2))
            .toUtc()
            .toIso8601String();
        final days = since == null
            ? <DateTime>{}
            : {...activePrevCommits!.days};
        var count = 0;
        var hitLimit = false;
        for (var page = 1; page <= 5; page++) {
          final result = page == 1 && prefetchedCommits != null
              ? prefetchedCommits
              : await read(
                  commitsUri(selectedBranch, page, since: since),
                  useCache: since == null,
                );
          final List commits = result.data as List;
          count += commits.length;
          for (final entry in commits) {
            final commit = entry['commit'];
            final String date = commit['author']['date'];
            final day = CommitStreak.localDay(date);
            days.add(day);
            final String? login = entry['author']?['login'] ?? author;
            if (login != null) {
              (contributors[login.toLowerCase()] ??= <String>{}).add(
                day.toIso8601String(),
              );
            }
            if (entry['sha'] case final String sha) {
              recent[sha] = {
                'sha': sha,
                'date': date,
                'author': login ?? commit['author']['name'] ?? 'Unknown',
                'message': commit['message'] ?? '',
              };
            }
          }
          if (commits.length < 100) break;
          if (page == 5) hitLimit = true;
        }
        final limited =
            hitLimit ||
            count == 500 ||
            (since != null && activePrevCommits!.limited);
        final ordered = recent.values.toList()
          ..sort(
            (a, b) =>
                DateTime.parse(b['date']).compareTo(DateTime.parse(a['date'])),
          );
        commitDays = jsonEncode({
          'days': days.map((d) => d.toIso8601String()).toList(),
          'limited': limited,
          'recent': ordered.take(5).toList(),
          'contributors': contributors.map(
            (key, value) => MapEntry(key, value.toList()),
          ),
        });
      }

      final project = Project(
        author: author,
        commitDays: commitDays,
        repo: repo,
        branch: selectedBranch,
        isPrivate: data['private'] == true,
        status: data['archived'] == true
            ? 'Archived'
            : data['disabled'] == true
            ? 'Disabled'
            : 'Active',
        openItems: data['open_issues_count'],
        pushed: pushed,
        refreshed: DateTime.now(),
      );
      _projects[(repo, selectedBranch)] = project;
      return project;
    })().timeout(const Duration(seconds: 30));
  }
}

Future<Project> fetchProject(
  String repo,
  String? author,
  String? branch,
  String? token,
) async {
  final client = GitHubClient();
  try {
    return await client.fetch(repo, author, branch, token);
  } finally {
    client.close();
  }
}
