import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'github.dart';
import 'github_sync.dart';
import 'repository_catalog.dart';

typedef CalendarRequest = ({String login, DateTime today, bool branches});

class ContributionCalendar {
  final counts = <DateTime, int>{};
  final levels = <DateTime, int>{};
  String? warning;
  DateTime? first;
  static const scales = [
    'NONE',
    'FIRST_QUARTILE',
    'SECOND_QUARTILE',
    'THIRD_QUARTILE',
    'FOURTH_QUARTILE',
  ];

  ContributionCalendar();

  factory ContributionCalendar.profile(
    Map<String, dynamic> response,
    String login,
  ) {
    final viewer = response['data']?['viewer'];
    if (response['errors'] != null ||
        viewer?['login']?.toLowerCase() != login.toLowerCase()) {
      throw const FormatException(
        'GitHub could not return your profile. Check account access.',
      );
    }
    final result = ContributionCalendar();
    for (final week
        in viewer['contributionsCollection']['contributionCalendar']['weeks']) {
      for (final day in week['contributionDays']) {
        final date = DateTime.parse("${day['date']}T00:00:00Z");
        result.first ??= date;
        final int count = day['contributionCount'];
        if (count <= 0) continue;
        result.counts[date] = count;
        result.levels[date] = scales
            .indexOf(day['contributionLevel'])
            .clamp(1, 4);
      }
    }
    if (result.first == null) {
      throw const FormatException('Empty calendar response.');
    }
    return result;
  }

  Future<void> scan(
    RepositoryCatalog catalog,
    Tracking tracking,
    String login,
    DateTime today,
  ) async {
    const concurrency = 4;
    final seen = <String>{};
    first = today.subtract(const Duration(days: 364));
    var failed = 0;
    Object? fatal;
    final repos = (await catalog.repositories()).where(tracking.accepts).toList();
    final targets = <(String, String)>[];

    bool isFatal(FormatException e) =>
        e.message.contains('rate limit') || e.message.contains('expired');

    for (var i = 0; i < repos.length && fatal == null; i += concurrency) {
      final batch = repos.skip(i).take(concurrency);
      await Future.wait(
        batch.map((repo) async {
          try {
            final branches = await catalog.branches(repo.name);
            for (final branch in branches) {
              targets.add((repo.name, branch));
            }
          } on FormatException catch (e) {
            if (isFatal(e)) {
              fatal ??= e;
            } else {
              failed++;
            }
          }
        }),
      );
    }
    if (fatal != null) throw fatal!;

    for (var i = 0; i < targets.length && fatal == null; i += concurrency) {
      final batch = targets.skip(i).take(concurrency);
      await Future.wait(
        batch.map((target) async {
          if (fatal != null) return;
          try {
            await for (final entry in catalog.commits(
              target.$1,
              target.$2,
              login,
              first!,
            )) {
              if (!seen.add(entry['sha'] as String)) continue;
              final date = DateTime.parse(
                entry['commit']['author']['date'],
              ).toUtc();
              final day = DateTime.utc(date.year, date.month, date.day);
              if (day.isBefore(first!) || day.isAfter(today)) continue;
              final count = counts.update(day, (v) => v + 1, ifAbsent: () => 1);
              levels[day] = count >= 10
                  ? 4
                  : count >= 5
                  ? 3
                  : count >= 2
                  ? 2
                  : 1;
            }
          } on FormatException catch (e) {
            if (isFatal(e)) {
              fatal ??= e;
            } else {
              failed++;
            }
          }
        }),
      );
    }
    if (fatal != null) throw fatal!;
    if (failed > 0) {
      warning =
          'Incomplete scan · $failed repositories could not be fully read.';
    }
  }

  String encode() => jsonEncode({
    'first': first!.toIso8601String(),
    'days': [
      for (final e in counts.entries)
        [e.key.toIso8601String(), e.value, levels[e.key]],
    ],
  });
  factory ContributionCalendar.cached(String raw) {
    final data = jsonDecode(raw);
    final result = ContributionCalendar()
      ..first = DateTime.parse(data['first']);
    for (final row in data['days']) {
      final day = DateTime.parse(row[0]);
      result.counts[day] = row[1];
      result.levels[day] = row[2];
    }
    return result;
  }
}

Future<ContributionCalendar> loadProfile(
  HttpClient client,
  String token,
  String login,
) async {
  final request = await client.postUrl(Uri.https('api.github.com', '/graphql'));
  request.followRedirects = false;
  request.headers.set(HttpHeaders.authorizationHeader, 'Bearer $token');
  request.headers.contentType = ContentType.json;
  request.write(
    jsonEncode({
      'query': '''query EpochCalendar {
    viewer { login contributionsCollection { contributionCalendar {
      weeks { contributionDays { date contributionCount contributionLevel } }
    } } }
  }''',
    }),
  );
  final response = await request.close();
  if (response.statusCode != 200) {
    await response.drain<void>();
    throw const FormatException(
      'GitHub profile unavailable. Check account permissions or reconnect.',
    );
  }
  final body = await jsonUtf8Decoder.bind(response).single as Map<String, dynamic>;
  return ContributionCalendar.profile(body, login);
}

final cachedCalendarProvider = FutureProvider.autoDispose
    .family<ContributionCalendar?, ({String login, bool branches})>((
      ref,
      key,
    ) async {
      try {
        final raw = await vault.read(
          key: 'calendar.${key.login}.${key.branches}',
        );
        return raw == null ? null : ContributionCalendar.cached(raw);
      } catch (_) {
        return null;
      }
    }, retry: (_, _) => null);

final calendarProvider = FutureProvider.autoDispose
    .family<ContributionCalendar, CalendarRequest>((ref, key) async {
      final cache = 'calendar.${key.login}.${key.branches}';
      try {
        final token = await accountToken();
        if (token == null || !ref.mounted) {
          throw const FormatException('Reconnect your GitHub account.');
        }
        final ContributionCalendar result;
        if (key.branches) {
          final catalog = RepositoryCatalog(token);
          ref.onDispose(catalog.close);
          result = ContributionCalendar();
          try {
            await result.scan(
              catalog,
              await trackingFor(key.login) ?? Tracking(),
              key.login,
              key.today,
            );
          } finally {
            catalog.close();
          }
        } else {
          final client = HttpClient()..userAgent = 'Epoch-Planner';
          ref.onDispose(() => client.close(force: true));
          try {
            result = await loadProfile(
              client,
              token,
              key.login,
            ).timeout(const Duration(seconds: 25));
          } finally {
            client.close(force: true);
          }
        }
        if (ref.mounted &&
            result.warning == null &&
            await vault.read(key: 'github.login') == key.login) {
          await vault.write(key: cache, value: result.encode());
        }
        if (ref.mounted) {
          final link = ref.keepAlive();
          final expiry = Timer(const Duration(minutes: 10), link.close);
          ref.onDispose(expiry.cancel);
        }
        return result;
      } catch (_) {
        if (!ref.mounted) rethrow;
        final saved = await vault.read(key: cache);
        if (saved == null) rethrow;
        return ContributionCalendar.cached(saved)
          ..warning = 'Showing saved activity. Refresh to try again.';
      }
    });
