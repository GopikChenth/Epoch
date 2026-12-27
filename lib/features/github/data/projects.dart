import 'package:drift/drift.dart';

class Projects extends Table {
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
