import 'package:drift/drift.dart';
import '../../habits/data/habit_tables.dart';

class CodingLinks extends Table {
  TextColumn get login => text()();
  TextColumn get repo => text()();
  TextColumn get branch => text()();
  IntColumn get habit =>
      integer().references(Habits, #id, onDelete: KeyAction.cascade)();
  DateTimeColumn get since => dateTime()();
  TextColumn get applied => text().withDefault(const Constant('[]'))();
  @override
  Set<Column> get primaryKey => {repo, branch};
  @override
  List<String> get customConstraints => [
    'FOREIGN KEY(repo, branch) REFERENCES projects(repo, branch) ON DELETE CASCADE',
  ];
}

class Projects extends Table {
  BoolColumn get archived => boolean().nullable()();
  BoolColumn get isPrivate => boolean().withDefault(const Constant(false))();
  TextColumn get author => text().nullable()();
  TextColumn get commitDays => text().nullable()();
  TextColumn get repo => text()();
  TextColumn get branch => text()();
  TextColumn get status => text()();
  IntColumn get openItems => integer()();
  DateTimeColumn get pushed => dateTime().nullable()();
  DateTimeColumn get refreshed => dateTime()();
  @override
  Set<Column> get primaryKey => {repo, branch};
}
