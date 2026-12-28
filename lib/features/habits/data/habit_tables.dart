import 'package:drift/drift.dart';

@TableIndex(name: 'habits_first_day_idx', columns: {#firstDay})
class Habits extends Table {
  IntColumn get weeklyGoal => integer().nullable()();
  IntColumn get id => integer().autoIncrement()();
  TextColumn get title => text()();
  DateTimeColumn get firstDay => dateTime()();
  IntColumn get timeMinutes => integer().nullable()();
  TextColumn get description => text().withDefault(const Constant(''))();
  IntColumn get weekdays => integer().withDefault(const Constant(127))();
  RealColumn get target => real().nullable()();
  TextColumn get unit => text().withDefault(const Constant(''))();
  BoolColumn get reminder => boolean().withDefault(const Constant(false))();
}

class HabitLogs extends Table {
  TextColumn get recovery => text().nullable()();
  IntColumn get habit =>
      integer().references(Habits, #id, onDelete: KeyAction.cascade)();
  DateTimeColumn get day => dateTime()();
  RealColumn get amount => real().nullable()();
  @override
  Set<Column> get primaryKey => {habit, day};
}
