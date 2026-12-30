import 'package:epoch/features/github/data/contribution_calendar.dart';
import 'package:epoch/features/github/data/repository_catalog.dart';
import 'package:flutter_test/flutter_test.dart';

class Catalog extends RepositoryCatalog {
  Catalog() : super('test');
  @override
  Future<List<Repository>> repositories() async => [
    (name: 'org/project', branch: 'main', private: false),
  ];
  @override
  Future<List<String>> branches(String repo) async => ['main', 'feature'];
  @override
  Stream<Map<String, dynamic>> commits(
    String repo,
    String branch,
    String login,
    DateTime since,
  ) async* {
    expect(login, 'alex');
    for (final sha in ['same', if (branch == 'feature') 'new']) {
      yield {
        'sha': sha,
        'commit': {
          'author': {'date': '2026-12-30T09:00:00Z'},
        },
      };
    }
  }
}

void main() {
  final today = DateTime.utc(2026, 12, 30);
  test(
    'GraphQL contribution totals, inactive days and levels survive caching',
    () {
      final profile = ContributionCalendar.profile({
        'data': {
          'viewer': {
            'login': 'Alex',
            'contributionsCollection': {
              'contributionCalendar': {
                'weeks': [
                  {
                    'contributionDays': [
                      {
                        'date': '2026-12-29',
                        'contributionCount': 0,
                        'contributionLevel': 'NONE',
                      },
                      {
                        'date': '2026-12-30',
                        'contributionCount': 11,
                        'contributionLevel': 'FOURTH_QUARTILE',
                      },
                    ],
                  },
                ],
              },
            },
          },
        },
      }, 'alex');
      final cached = ContributionCalendar.cached(profile.encode());
      expect(cached.counts, {today: 11});
      expect(cached.levels[today], 4);
      expect(cached.first, DateTime.utc(2026, 12, 29));
    },
  );
  test(
    'Shared commits count once and feature-only commits count too',
    () async {
      final catalog = Catalog();
      addTearDown(catalog.close);
      final calendar = ContributionCalendar();
      await calendar.scan(catalog, Tracking(), 'alex', today);
      expect(calendar.counts, {today: 2});
    },
  );
}
