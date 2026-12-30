import 'dart:convert';
import 'dart:io';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:epoch/data/database/app_database.dart';
import 'package:epoch/features/github/data/github.dart';
import 'package:epoch/features/github/data/github_sync.dart';
import 'package:epoch/features/github/data/repository_catalog.dart';

void main() {
  test(
    'Catalog pages through authenticated projects and branch choices',
    () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => server.close(force: true));
      final catalog = RepositoryCatalog(
        'test',
        base: Uri.parse('http://127.0.0.1:${server.port}'),
      );
      addTearDown(catalog.close);
      server.listen((request) async {
        expect(
          request.headers.value(HttpHeaders.authorizationHeader),
          'Bearer test',
        );
        final page = int.parse(request.uri.queryParameters['page']!);
        if (request.uri.path == '/user/repos') {
          request.response.write(
            jsonEncode(
              List.generate(
                page == 1 ? 100 : 1,
                (i) => {
                  'full_name': 'Org/Project$page-$i',
                  'private': page == 2,
                  'default_branch': 'main',
                },
              ),
            ),
          );
        } else {
          expect(request.uri.path, '/repos/org/project2-0/branches');
          request.response.write(
            jsonEncode([
              {'name': 'feature/test'},
            ]),
          );
        }
        await request.response.close();
      });
      final repos = await catalog.repositories();
      expect(repos.length, 101);
      expect(repos.last.name, 'org/project2-0');
      expect(repos.last.private, isTrue);
      expect(await catalog.branches(repos.last.name), ['feature/test']);
      final settings = Tracking();
      expect(repos.where(settings.accepts).length, 100);
      settings.select(repos.first.name, false);
      settings.private = true;
      final restored = Tracking.decode(settings.encode());
      expect(restored.accepts(repos.first), isFalse);
      expect(restored.accepts(repos.last), isTrue);
      restored.all = false;
      expect(restored.accepts(repos.last), isFalse);
      restored.select(repos.last.name, true);
      expect(restored.accepts(repos.last), isTrue);
    },
  );
  test(
    'Sync preserves manual filters, honors choices and imports new repos once',
    () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final client = FakeClient();
      addTearDown(client.close);
      final repos = [
        (name: 'a/one', branch: 'main', private: false),
        (name: 'a/two', branch: 'dev', private: true),
        (name: 'a/three', branch: 'main', private: false),
      ];
      final settings = Tracking()..select('a/three', false);
      await storeProject(
        db,
        await client.fetch('a/one', 'existing', 'main', null),
      );
      final result = await importRepositories(
        db,
        client,
        repos,
        settings,
        'me',
        'test',
      );
      expect(result.synced, 1);
      expect((await db.select(db.projects).getSingle()).author, 'existing');
      settings.private = true;
      settings.branches['a/two'] = 'feature/test';
      Future<int> discover() async => (await importRepositories(
        db,
        client,
        repos,
        Tracking.decode(settings.encode()),
        'me',
        'test',
        missingOnly: true,
      )).synced;
      expect(await discover(), 1);
      expect(await discover(), 0);
      final saved = await db.select(db.projects).get();
      expect(saved.length, 2);
      final project = saved.singleWhere((p) => p.repo == 'a/two');
      expect(project.branch, 'feature/test');
      expect(project.author, 'me');
      expect(project.isPrivate, isTrue);
    },
  );
}

class FakeClient extends GitHubClient {
  @override
  Future<Project> fetch(
    String repo,
    String? author,
    String? branch,
    String? token,
  ) async => Project(
    repo: repo,
    branch: branch!,
    isPrivate: repo == 'a/two',
    author: author,
    status: 'Active',
    openItems: 0,
    refreshed: DateTime.now(),
  );
}
