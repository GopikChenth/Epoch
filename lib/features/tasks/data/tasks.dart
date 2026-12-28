import 'package:drift/drift.dart';

@TableIndex(name: 'tasks_day_idx', columns: {#day})
class Tasks extends Table {
  IntColumn get reminderMinutes => integer().nullable()();
  IntColumn get id => integer().autoIncrement()();
  TextColumn get title => text()();
  DateTimeColumn get day => dateTime()();
  BoolColumn get done => boolean().withDefault(const Constant(false))();
}
