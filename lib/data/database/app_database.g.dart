// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'app_database.dart';

// ignore_for_file: type=lint
class $HabitsTable extends Habits with TableInfo<$HabitsTable, Habit> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $HabitsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _weeklyGoalMeta = const VerificationMeta(
    'weeklyGoal',
  );
  @override
  late final GeneratedColumn<int> weeklyGoal = GeneratedColumn<int>(
    'weekly_goal',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _firstDayMeta = const VerificationMeta(
    'firstDay',
  );
  @override
  late final GeneratedColumn<DateTime> firstDay = GeneratedColumn<DateTime>(
    'first_day',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _timeMinutesMeta = const VerificationMeta(
    'timeMinutes',
  );
  @override
  late final GeneratedColumn<int> timeMinutes = GeneratedColumn<int>(
    'time_minutes',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _descriptionMeta = const VerificationMeta(
    'description',
  );
  @override
  late final GeneratedColumn<String> description = GeneratedColumn<String>(
    'description',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _weekdaysMeta = const VerificationMeta(
    'weekdays',
  );
  @override
  late final GeneratedColumn<int> weekdays = GeneratedColumn<int>(
    'weekdays',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(127),
  );
  static const VerificationMeta _targetMeta = const VerificationMeta('target');
  @override
  late final GeneratedColumn<double> target = GeneratedColumn<double>(
    'target',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _unitMeta = const VerificationMeta('unit');
  @override
  late final GeneratedColumn<String> unit = GeneratedColumn<String>(
    'unit',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _reminderMeta = const VerificationMeta(
    'reminder',
  );
  @override
  late final GeneratedColumn<bool> reminder = GeneratedColumn<bool>(
    'reminder',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("reminder" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [
    weeklyGoal,
    id,
    title,
    firstDay,
    timeMinutes,
    description,
    weekdays,
    target,
    unit,
    reminder,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'habits';
  @override
  VerificationContext validateIntegrity(
    Insertable<Habit> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('weekly_goal')) {
      context.handle(
        _weeklyGoalMeta,
        weeklyGoal.isAcceptableOrUnknown(data['weekly_goal']!, _weeklyGoalMeta),
      );
    }
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('first_day')) {
      context.handle(
        _firstDayMeta,
        firstDay.isAcceptableOrUnknown(data['first_day']!, _firstDayMeta),
      );
    } else if (isInserting) {
      context.missing(_firstDayMeta);
    }
    if (data.containsKey('time_minutes')) {
      context.handle(
        _timeMinutesMeta,
        timeMinutes.isAcceptableOrUnknown(
          data['time_minutes']!,
          _timeMinutesMeta,
        ),
      );
    }
    if (data.containsKey('description')) {
      context.handle(
        _descriptionMeta,
        description.isAcceptableOrUnknown(
          data['description']!,
          _descriptionMeta,
        ),
      );
    }
    if (data.containsKey('weekdays')) {
      context.handle(
        _weekdaysMeta,
        weekdays.isAcceptableOrUnknown(data['weekdays']!, _weekdaysMeta),
      );
    }
    if (data.containsKey('target')) {
      context.handle(
        _targetMeta,
        target.isAcceptableOrUnknown(data['target']!, _targetMeta),
      );
    }
    if (data.containsKey('unit')) {
      context.handle(
        _unitMeta,
        unit.isAcceptableOrUnknown(data['unit']!, _unitMeta),
      );
    }
    if (data.containsKey('reminder')) {
      context.handle(
        _reminderMeta,
        reminder.isAcceptableOrUnknown(data['reminder']!, _reminderMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Habit map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Habit(
      weeklyGoal: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}weekly_goal'],
      ),
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      firstDay: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}first_day'],
      )!,
      timeMinutes: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}time_minutes'],
      ),
      description: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}description'],
      )!,
      weekdays: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}weekdays'],
      )!,
      target: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}target'],
      ),
      unit: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}unit'],
      )!,
      reminder: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}reminder'],
      )!,
    );
  }

  @override
  $HabitsTable createAlias(String alias) {
    return $HabitsTable(attachedDatabase, alias);
  }
}

class Habit extends DataClass implements Insertable<Habit> {
  final int? weeklyGoal;
  final int id;
  final String title;
  final DateTime firstDay;
  final int? timeMinutes;
  final String description;
  final int weekdays;
  final double? target;
  final String unit;
  final bool reminder;
  const Habit({
    this.weeklyGoal,
    required this.id,
    required this.title,
    required this.firstDay,
    this.timeMinutes,
    required this.description,
    required this.weekdays,
    this.target,
    required this.unit,
    required this.reminder,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (!nullToAbsent || weeklyGoal != null) {
      map['weekly_goal'] = Variable<int>(weeklyGoal);
    }
    map['id'] = Variable<int>(id);
    map['title'] = Variable<String>(title);
    map['first_day'] = Variable<DateTime>(firstDay);
    if (!nullToAbsent || timeMinutes != null) {
      map['time_minutes'] = Variable<int>(timeMinutes);
    }
    map['description'] = Variable<String>(description);
    map['weekdays'] = Variable<int>(weekdays);
    if (!nullToAbsent || target != null) {
      map['target'] = Variable<double>(target);
    }
    map['unit'] = Variable<String>(unit);
    map['reminder'] = Variable<bool>(reminder);
    return map;
  }

  HabitsCompanion toCompanion(bool nullToAbsent) {
    return HabitsCompanion(
      weeklyGoal: weeklyGoal == null && nullToAbsent
          ? const Value.absent()
          : Value(weeklyGoal),
      id: Value(id),
      title: Value(title),
      firstDay: Value(firstDay),
      timeMinutes: timeMinutes == null && nullToAbsent
          ? const Value.absent()
          : Value(timeMinutes),
      description: Value(description),
      weekdays: Value(weekdays),
      target: target == null && nullToAbsent
          ? const Value.absent()
          : Value(target),
      unit: Value(unit),
      reminder: Value(reminder),
    );
  }

  factory Habit.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Habit(
      weeklyGoal: serializer.fromJson<int?>(json['weeklyGoal']),
      id: serializer.fromJson<int>(json['id']),
      title: serializer.fromJson<String>(json['title']),
      firstDay: serializer.fromJson<DateTime>(json['firstDay']),
      timeMinutes: serializer.fromJson<int?>(json['timeMinutes']),
      description: serializer.fromJson<String>(json['description']),
      weekdays: serializer.fromJson<int>(json['weekdays']),
      target: serializer.fromJson<double?>(json['target']),
      unit: serializer.fromJson<String>(json['unit']),
      reminder: serializer.fromJson<bool>(json['reminder']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'weeklyGoal': serializer.toJson<int?>(weeklyGoal),
      'id': serializer.toJson<int>(id),
      'title': serializer.toJson<String>(title),
      'firstDay': serializer.toJson<DateTime>(firstDay),
      'timeMinutes': serializer.toJson<int?>(timeMinutes),
      'description': serializer.toJson<String>(description),
      'weekdays': serializer.toJson<int>(weekdays),
      'target': serializer.toJson<double?>(target),
      'unit': serializer.toJson<String>(unit),
      'reminder': serializer.toJson<bool>(reminder),
    };
  }

  Habit copyWith({
    Value<int?> weeklyGoal = const Value.absent(),
    int? id,
    String? title,
    DateTime? firstDay,
    Value<int?> timeMinutes = const Value.absent(),
    String? description,
    int? weekdays,
    Value<double?> target = const Value.absent(),
    String? unit,
    bool? reminder,
  }) => Habit(
    weeklyGoal: weeklyGoal.present ? weeklyGoal.value : this.weeklyGoal,
    id: id ?? this.id,
    title: title ?? this.title,
    firstDay: firstDay ?? this.firstDay,
    timeMinutes: timeMinutes.present ? timeMinutes.value : this.timeMinutes,
    description: description ?? this.description,
    weekdays: weekdays ?? this.weekdays,
    target: target.present ? target.value : this.target,
    unit: unit ?? this.unit,
    reminder: reminder ?? this.reminder,
  );
  Habit copyWithCompanion(HabitsCompanion data) {
    return Habit(
      weeklyGoal: data.weeklyGoal.present
          ? data.weeklyGoal.value
          : this.weeklyGoal,
      id: data.id.present ? data.id.value : this.id,
      title: data.title.present ? data.title.value : this.title,
      firstDay: data.firstDay.present ? data.firstDay.value : this.firstDay,
      timeMinutes: data.timeMinutes.present
          ? data.timeMinutes.value
          : this.timeMinutes,
      description: data.description.present
          ? data.description.value
          : this.description,
      weekdays: data.weekdays.present ? data.weekdays.value : this.weekdays,
      target: data.target.present ? data.target.value : this.target,
      unit: data.unit.present ? data.unit.value : this.unit,
      reminder: data.reminder.present ? data.reminder.value : this.reminder,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Habit(')
          ..write('weeklyGoal: $weeklyGoal, ')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('firstDay: $firstDay, ')
          ..write('timeMinutes: $timeMinutes, ')
          ..write('description: $description, ')
          ..write('weekdays: $weekdays, ')
          ..write('target: $target, ')
          ..write('unit: $unit, ')
          ..write('reminder: $reminder')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    weeklyGoal,
    id,
    title,
    firstDay,
    timeMinutes,
    description,
    weekdays,
    target,
    unit,
    reminder,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Habit &&
          other.weeklyGoal == this.weeklyGoal &&
          other.id == this.id &&
          other.title == this.title &&
          other.firstDay == this.firstDay &&
          other.timeMinutes == this.timeMinutes &&
          other.description == this.description &&
          other.weekdays == this.weekdays &&
          other.target == this.target &&
          other.unit == this.unit &&
          other.reminder == this.reminder);
}

class HabitsCompanion extends UpdateCompanion<Habit> {
  final Value<int?> weeklyGoal;
  final Value<int> id;
  final Value<String> title;
  final Value<DateTime> firstDay;
  final Value<int?> timeMinutes;
  final Value<String> description;
  final Value<int> weekdays;
  final Value<double?> target;
  final Value<String> unit;
  final Value<bool> reminder;
  const HabitsCompanion({
    this.weeklyGoal = const Value.absent(),
    this.id = const Value.absent(),
    this.title = const Value.absent(),
    this.firstDay = const Value.absent(),
    this.timeMinutes = const Value.absent(),
    this.description = const Value.absent(),
    this.weekdays = const Value.absent(),
    this.target = const Value.absent(),
    this.unit = const Value.absent(),
    this.reminder = const Value.absent(),
  });
  HabitsCompanion.insert({
    this.weeklyGoal = const Value.absent(),
    this.id = const Value.absent(),
    required String title,
    required DateTime firstDay,
    this.timeMinutes = const Value.absent(),
    this.description = const Value.absent(),
    this.weekdays = const Value.absent(),
    this.target = const Value.absent(),
    this.unit = const Value.absent(),
    this.reminder = const Value.absent(),
  }) : title = Value(title),
       firstDay = Value(firstDay);
  static Insertable<Habit> custom({
    Expression<int>? weeklyGoal,
    Expression<int>? id,
    Expression<String>? title,
    Expression<DateTime>? firstDay,
    Expression<int>? timeMinutes,
    Expression<String>? description,
    Expression<int>? weekdays,
    Expression<double>? target,
    Expression<String>? unit,
    Expression<bool>? reminder,
  }) {
    return RawValuesInsertable({
      if (weeklyGoal != null) 'weekly_goal': weeklyGoal,
      if (id != null) 'id': id,
      if (title != null) 'title': title,
      if (firstDay != null) 'first_day': firstDay,
      if (timeMinutes != null) 'time_minutes': timeMinutes,
      if (description != null) 'description': description,
      if (weekdays != null) 'weekdays': weekdays,
      if (target != null) 'target': target,
      if (unit != null) 'unit': unit,
      if (reminder != null) 'reminder': reminder,
    });
  }

  HabitsCompanion copyWith({
    Value<int?>? weeklyGoal,
    Value<int>? id,
    Value<String>? title,
    Value<DateTime>? firstDay,
    Value<int?>? timeMinutes,
    Value<String>? description,
    Value<int>? weekdays,
    Value<double?>? target,
    Value<String>? unit,
    Value<bool>? reminder,
  }) {
    return HabitsCompanion(
      weeklyGoal: weeklyGoal ?? this.weeklyGoal,
      id: id ?? this.id,
      title: title ?? this.title,
      firstDay: firstDay ?? this.firstDay,
      timeMinutes: timeMinutes ?? this.timeMinutes,
      description: description ?? this.description,
      weekdays: weekdays ?? this.weekdays,
      target: target ?? this.target,
      unit: unit ?? this.unit,
      reminder: reminder ?? this.reminder,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (weeklyGoal.present) {
      map['weekly_goal'] = Variable<int>(weeklyGoal.value);
    }
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (firstDay.present) {
      map['first_day'] = Variable<DateTime>(firstDay.value);
    }
    if (timeMinutes.present) {
      map['time_minutes'] = Variable<int>(timeMinutes.value);
    }
    if (description.present) {
      map['description'] = Variable<String>(description.value);
    }
    if (weekdays.present) {
      map['weekdays'] = Variable<int>(weekdays.value);
    }
    if (target.present) {
      map['target'] = Variable<double>(target.value);
    }
    if (unit.present) {
      map['unit'] = Variable<String>(unit.value);
    }
    if (reminder.present) {
      map['reminder'] = Variable<bool>(reminder.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('HabitsCompanion(')
          ..write('weeklyGoal: $weeklyGoal, ')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('firstDay: $firstDay, ')
          ..write('timeMinutes: $timeMinutes, ')
          ..write('description: $description, ')
          ..write('weekdays: $weekdays, ')
          ..write('target: $target, ')
          ..write('unit: $unit, ')
          ..write('reminder: $reminder')
          ..write(')'))
        .toString();
  }
}

class $HabitLogsTable extends HabitLogs
    with TableInfo<$HabitLogsTable, HabitLog> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $HabitLogsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _recoveryMeta = const VerificationMeta(
    'recovery',
  );
  @override
  late final GeneratedColumn<String> recovery = GeneratedColumn<String>(
    'recovery',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _habitMeta = const VerificationMeta('habit');
  @override
  late final GeneratedColumn<int> habit = GeneratedColumn<int>(
    'habit',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'REFERENCES habits (id) ON DELETE CASCADE',
    ),
  );
  static const VerificationMeta _dayMeta = const VerificationMeta('day');
  @override
  late final GeneratedColumn<DateTime> day = GeneratedColumn<DateTime>(
    'day',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _amountMeta = const VerificationMeta('amount');
  @override
  late final GeneratedColumn<double> amount = GeneratedColumn<double>(
    'amount',
    aliasedName,
    true,
    type: DriftSqlType.double,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [recovery, habit, day, amount];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'habit_logs';
  @override
  VerificationContext validateIntegrity(
    Insertable<HabitLog> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('recovery')) {
      context.handle(
        _recoveryMeta,
        recovery.isAcceptableOrUnknown(data['recovery']!, _recoveryMeta),
      );
    }
    if (data.containsKey('habit')) {
      context.handle(
        _habitMeta,
        habit.isAcceptableOrUnknown(data['habit']!, _habitMeta),
      );
    } else if (isInserting) {
      context.missing(_habitMeta);
    }
    if (data.containsKey('day')) {
      context.handle(
        _dayMeta,
        day.isAcceptableOrUnknown(data['day']!, _dayMeta),
      );
    } else if (isInserting) {
      context.missing(_dayMeta);
    }
    if (data.containsKey('amount')) {
      context.handle(
        _amountMeta,
        amount.isAcceptableOrUnknown(data['amount']!, _amountMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {habit, day};
  @override
  HabitLog map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return HabitLog(
      recovery: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}recovery'],
      ),
      habit: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}habit'],
      )!,
      day: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}day'],
      )!,
      amount: attachedDatabase.typeMapping.read(
        DriftSqlType.double,
        data['${effectivePrefix}amount'],
      ),
    );
  }

  @override
  $HabitLogsTable createAlias(String alias) {
    return $HabitLogsTable(attachedDatabase, alias);
  }
}

class HabitLog extends DataClass implements Insertable<HabitLog> {
  final String? recovery;
  final int habit;
  final DateTime day;
  final double? amount;
  const HabitLog({
    this.recovery,
    required this.habit,
    required this.day,
    this.amount,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (!nullToAbsent || recovery != null) {
      map['recovery'] = Variable<String>(recovery);
    }
    map['habit'] = Variable<int>(habit);
    map['day'] = Variable<DateTime>(day);
    if (!nullToAbsent || amount != null) {
      map['amount'] = Variable<double>(amount);
    }
    return map;
  }

  HabitLogsCompanion toCompanion(bool nullToAbsent) {
    return HabitLogsCompanion(
      recovery: recovery == null && nullToAbsent
          ? const Value.absent()
          : Value(recovery),
      habit: Value(habit),
      day: Value(day),
      amount: amount == null && nullToAbsent
          ? const Value.absent()
          : Value(amount),
    );
  }

  factory HabitLog.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return HabitLog(
      recovery: serializer.fromJson<String?>(json['recovery']),
      habit: serializer.fromJson<int>(json['habit']),
      day: serializer.fromJson<DateTime>(json['day']),
      amount: serializer.fromJson<double?>(json['amount']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'recovery': serializer.toJson<String?>(recovery),
      'habit': serializer.toJson<int>(habit),
      'day': serializer.toJson<DateTime>(day),
      'amount': serializer.toJson<double?>(amount),
    };
  }

  HabitLog copyWith({
    Value<String?> recovery = const Value.absent(),
    int? habit,
    DateTime? day,
    Value<double?> amount = const Value.absent(),
  }) => HabitLog(
    recovery: recovery.present ? recovery.value : this.recovery,
    habit: habit ?? this.habit,
    day: day ?? this.day,
    amount: amount.present ? amount.value : this.amount,
  );
  HabitLog copyWithCompanion(HabitLogsCompanion data) {
    return HabitLog(
      recovery: data.recovery.present ? data.recovery.value : this.recovery,
      habit: data.habit.present ? data.habit.value : this.habit,
      day: data.day.present ? data.day.value : this.day,
      amount: data.amount.present ? data.amount.value : this.amount,
    );
  }

  @override
  String toString() {
    return (StringBuffer('HabitLog(')
          ..write('recovery: $recovery, ')
          ..write('habit: $habit, ')
          ..write('day: $day, ')
          ..write('amount: $amount')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(recovery, habit, day, amount);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is HabitLog &&
          other.recovery == this.recovery &&
          other.habit == this.habit &&
          other.day == this.day &&
          other.amount == this.amount);
}

class HabitLogsCompanion extends UpdateCompanion<HabitLog> {
  final Value<String?> recovery;
  final Value<int> habit;
  final Value<DateTime> day;
  final Value<double?> amount;
  final Value<int> rowid;
  const HabitLogsCompanion({
    this.recovery = const Value.absent(),
    this.habit = const Value.absent(),
    this.day = const Value.absent(),
    this.amount = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  HabitLogsCompanion.insert({
    this.recovery = const Value.absent(),
    required int habit,
    required DateTime day,
    this.amount = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : habit = Value(habit),
       day = Value(day);
  static Insertable<HabitLog> custom({
    Expression<String>? recovery,
    Expression<int>? habit,
    Expression<DateTime>? day,
    Expression<double>? amount,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (recovery != null) 'recovery': recovery,
      if (habit != null) 'habit': habit,
      if (day != null) 'day': day,
      if (amount != null) 'amount': amount,
      if (rowid != null) 'rowid': rowid,
    });
  }

  HabitLogsCompanion copyWith({
    Value<String?>? recovery,
    Value<int>? habit,
    Value<DateTime>? day,
    Value<double?>? amount,
    Value<int>? rowid,
  }) {
    return HabitLogsCompanion(
      recovery: recovery ?? this.recovery,
      habit: habit ?? this.habit,
      day: day ?? this.day,
      amount: amount ?? this.amount,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (recovery.present) {
      map['recovery'] = Variable<String>(recovery.value);
    }
    if (habit.present) {
      map['habit'] = Variable<int>(habit.value);
    }
    if (day.present) {
      map['day'] = Variable<DateTime>(day.value);
    }
    if (amount.present) {
      map['amount'] = Variable<double>(amount.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('HabitLogsCompanion(')
          ..write('recovery: $recovery, ')
          ..write('habit: $habit, ')
          ..write('day: $day, ')
          ..write('amount: $amount, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $TasksTable extends Tasks with TableInfo<$TasksTable, Task> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $TasksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _reminderMinutesMeta = const VerificationMeta(
    'reminderMinutes',
  );
  @override
  late final GeneratedColumn<int> reminderMinutes = GeneratedColumn<int>(
    'reminder_minutes',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _dayMeta = const VerificationMeta('day');
  @override
  late final GeneratedColumn<DateTime> day = GeneratedColumn<DateTime>(
    'day',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _doneMeta = const VerificationMeta('done');
  @override
  late final GeneratedColumn<bool> done = GeneratedColumn<bool>(
    'done',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("done" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [reminderMinutes, id, title, day, done];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'tasks';
  @override
  VerificationContext validateIntegrity(
    Insertable<Task> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('reminder_minutes')) {
      context.handle(
        _reminderMinutesMeta,
        reminderMinutes.isAcceptableOrUnknown(
          data['reminder_minutes']!,
          _reminderMinutesMeta,
        ),
      );
    }
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('day')) {
      context.handle(
        _dayMeta,
        day.isAcceptableOrUnknown(data['day']!, _dayMeta),
      );
    } else if (isInserting) {
      context.missing(_dayMeta);
    }
    if (data.containsKey('done')) {
      context.handle(
        _doneMeta,
        done.isAcceptableOrUnknown(data['done']!, _doneMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  Task map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Task(
      reminderMinutes: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}reminder_minutes'],
      ),
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      day: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}day'],
      )!,
      done: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}done'],
      )!,
    );
  }

  @override
  $TasksTable createAlias(String alias) {
    return $TasksTable(attachedDatabase, alias);
  }
}

class Task extends DataClass implements Insertable<Task> {
  final int? reminderMinutes;
  final int id;
  final String title;
  final DateTime day;
  final bool done;
  const Task({
    this.reminderMinutes,
    required this.id,
    required this.title,
    required this.day,
    required this.done,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (!nullToAbsent || reminderMinutes != null) {
      map['reminder_minutes'] = Variable<int>(reminderMinutes);
    }
    map['id'] = Variable<int>(id);
    map['title'] = Variable<String>(title);
    map['day'] = Variable<DateTime>(day);
    map['done'] = Variable<bool>(done);
    return map;
  }

  TasksCompanion toCompanion(bool nullToAbsent) {
    return TasksCompanion(
      reminderMinutes: reminderMinutes == null && nullToAbsent
          ? const Value.absent()
          : Value(reminderMinutes),
      id: Value(id),
      title: Value(title),
      day: Value(day),
      done: Value(done),
    );
  }

  factory Task.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Task(
      reminderMinutes: serializer.fromJson<int?>(json['reminderMinutes']),
      id: serializer.fromJson<int>(json['id']),
      title: serializer.fromJson<String>(json['title']),
      day: serializer.fromJson<DateTime>(json['day']),
      done: serializer.fromJson<bool>(json['done']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'reminderMinutes': serializer.toJson<int?>(reminderMinutes),
      'id': serializer.toJson<int>(id),
      'title': serializer.toJson<String>(title),
      'day': serializer.toJson<DateTime>(day),
      'done': serializer.toJson<bool>(done),
    };
  }

  Task copyWith({
    Value<int?> reminderMinutes = const Value.absent(),
    int? id,
    String? title,
    DateTime? day,
    bool? done,
  }) => Task(
    reminderMinutes: reminderMinutes.present
        ? reminderMinutes.value
        : this.reminderMinutes,
    id: id ?? this.id,
    title: title ?? this.title,
    day: day ?? this.day,
    done: done ?? this.done,
  );
  Task copyWithCompanion(TasksCompanion data) {
    return Task(
      reminderMinutes: data.reminderMinutes.present
          ? data.reminderMinutes.value
          : this.reminderMinutes,
      id: data.id.present ? data.id.value : this.id,
      title: data.title.present ? data.title.value : this.title,
      day: data.day.present ? data.day.value : this.day,
      done: data.done.present ? data.done.value : this.done,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Task(')
          ..write('reminderMinutes: $reminderMinutes, ')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('day: $day, ')
          ..write('done: $done')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(reminderMinutes, id, title, day, done);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Task &&
          other.reminderMinutes == this.reminderMinutes &&
          other.id == this.id &&
          other.title == this.title &&
          other.day == this.day &&
          other.done == this.done);
}

class TasksCompanion extends UpdateCompanion<Task> {
  final Value<int?> reminderMinutes;
  final Value<int> id;
  final Value<String> title;
  final Value<DateTime> day;
  final Value<bool> done;
  const TasksCompanion({
    this.reminderMinutes = const Value.absent(),
    this.id = const Value.absent(),
    this.title = const Value.absent(),
    this.day = const Value.absent(),
    this.done = const Value.absent(),
  });
  TasksCompanion.insert({
    this.reminderMinutes = const Value.absent(),
    this.id = const Value.absent(),
    required String title,
    required DateTime day,
    this.done = const Value.absent(),
  }) : title = Value(title),
       day = Value(day);
  static Insertable<Task> custom({
    Expression<int>? reminderMinutes,
    Expression<int>? id,
    Expression<String>? title,
    Expression<DateTime>? day,
    Expression<bool>? done,
  }) {
    return RawValuesInsertable({
      if (reminderMinutes != null) 'reminder_minutes': reminderMinutes,
      if (id != null) 'id': id,
      if (title != null) 'title': title,
      if (day != null) 'day': day,
      if (done != null) 'done': done,
    });
  }

  TasksCompanion copyWith({
    Value<int?>? reminderMinutes,
    Value<int>? id,
    Value<String>? title,
    Value<DateTime>? day,
    Value<bool>? done,
  }) {
    return TasksCompanion(
      reminderMinutes: reminderMinutes ?? this.reminderMinutes,
      id: id ?? this.id,
      title: title ?? this.title,
      day: day ?? this.day,
      done: done ?? this.done,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (reminderMinutes.present) {
      map['reminder_minutes'] = Variable<int>(reminderMinutes.value);
    }
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (day.present) {
      map['day'] = Variable<DateTime>(day.value);
    }
    if (done.present) {
      map['done'] = Variable<bool>(done.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('TasksCompanion(')
          ..write('reminderMinutes: $reminderMinutes, ')
          ..write('id: $id, ')
          ..write('title: $title, ')
          ..write('day: $day, ')
          ..write('done: $done')
          ..write(')'))
        .toString();
  }
}

class $ProjectsTable extends Projects with TableInfo<$ProjectsTable, Project> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $ProjectsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _isPrivateMeta = const VerificationMeta(
    'isPrivate',
  );
  @override
  late final GeneratedColumn<bool> isPrivate = GeneratedColumn<bool>(
    'is_private',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("is_private" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _authorMeta = const VerificationMeta('author');
  @override
  late final GeneratedColumn<String> author = GeneratedColumn<String>(
    'author',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _commitDaysMeta = const VerificationMeta(
    'commitDays',
  );
  @override
  late final GeneratedColumn<String> commitDays = GeneratedColumn<String>(
    'commit_days',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _repoMeta = const VerificationMeta('repo');
  @override
  late final GeneratedColumn<String> repo = GeneratedColumn<String>(
    'repo',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _branchMeta = const VerificationMeta('branch');
  @override
  late final GeneratedColumn<String> branch = GeneratedColumn<String>(
    'branch',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _statusMeta = const VerificationMeta('status');
  @override
  late final GeneratedColumn<String> status = GeneratedColumn<String>(
    'status',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _openItemsMeta = const VerificationMeta(
    'openItems',
  );
  @override
  late final GeneratedColumn<int> openItems = GeneratedColumn<int>(
    'open_items',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _pushedMeta = const VerificationMeta('pushed');
  @override
  late final GeneratedColumn<DateTime> pushed = GeneratedColumn<DateTime>(
    'pushed',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _refreshedMeta = const VerificationMeta(
    'refreshed',
  );
  @override
  late final GeneratedColumn<DateTime> refreshed = GeneratedColumn<DateTime>(
    'refreshed',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    isPrivate,
    author,
    commitDays,
    repo,
    branch,
    status,
    openItems,
    pushed,
    refreshed,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'projects';
  @override
  VerificationContext validateIntegrity(
    Insertable<Project> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('is_private')) {
      context.handle(
        _isPrivateMeta,
        isPrivate.isAcceptableOrUnknown(data['is_private']!, _isPrivateMeta),
      );
    }
    if (data.containsKey('author')) {
      context.handle(
        _authorMeta,
        author.isAcceptableOrUnknown(data['author']!, _authorMeta),
      );
    }
    if (data.containsKey('commit_days')) {
      context.handle(
        _commitDaysMeta,
        commitDays.isAcceptableOrUnknown(data['commit_days']!, _commitDaysMeta),
      );
    }
    if (data.containsKey('repo')) {
      context.handle(
        _repoMeta,
        repo.isAcceptableOrUnknown(data['repo']!, _repoMeta),
      );
    } else if (isInserting) {
      context.missing(_repoMeta);
    }
    if (data.containsKey('branch')) {
      context.handle(
        _branchMeta,
        branch.isAcceptableOrUnknown(data['branch']!, _branchMeta),
      );
    } else if (isInserting) {
      context.missing(_branchMeta);
    }
    if (data.containsKey('status')) {
      context.handle(
        _statusMeta,
        status.isAcceptableOrUnknown(data['status']!, _statusMeta),
      );
    } else if (isInserting) {
      context.missing(_statusMeta);
    }
    if (data.containsKey('open_items')) {
      context.handle(
        _openItemsMeta,
        openItems.isAcceptableOrUnknown(data['open_items']!, _openItemsMeta),
      );
    } else if (isInserting) {
      context.missing(_openItemsMeta);
    }
    if (data.containsKey('pushed')) {
      context.handle(
        _pushedMeta,
        pushed.isAcceptableOrUnknown(data['pushed']!, _pushedMeta),
      );
    }
    if (data.containsKey('refreshed')) {
      context.handle(
        _refreshedMeta,
        refreshed.isAcceptableOrUnknown(data['refreshed']!, _refreshedMeta),
      );
    } else if (isInserting) {
      context.missing(_refreshedMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {repo, branch};
  @override
  Project map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return Project(
      isPrivate: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}is_private'],
      )!,
      author: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}author'],
      ),
      commitDays: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}commit_days'],
      ),
      repo: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}repo'],
      )!,
      branch: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}branch'],
      )!,
      status: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}status'],
      )!,
      openItems: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}open_items'],
      )!,
      pushed: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}pushed'],
      ),
      refreshed: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}refreshed'],
      )!,
    );
  }

  @override
  $ProjectsTable createAlias(String alias) {
    return $ProjectsTable(attachedDatabase, alias);
  }
}

class Project extends DataClass implements Insertable<Project> {
  final bool isPrivate;
  final String? author;
  final String? commitDays;
  final String repo;
  final String branch;
  final String status;
  final int openItems;
  final DateTime? pushed;
  final DateTime refreshed;
  const Project({
    required this.isPrivate,
    this.author,
    this.commitDays,
    required this.repo,
    required this.branch,
    required this.status,
    required this.openItems,
    this.pushed,
    required this.refreshed,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['is_private'] = Variable<bool>(isPrivate);
    if (!nullToAbsent || author != null) {
      map['author'] = Variable<String>(author);
    }
    if (!nullToAbsent || commitDays != null) {
      map['commit_days'] = Variable<String>(commitDays);
    }
    map['repo'] = Variable<String>(repo);
    map['branch'] = Variable<String>(branch);
    map['status'] = Variable<String>(status);
    map['open_items'] = Variable<int>(openItems);
    if (!nullToAbsent || pushed != null) {
      map['pushed'] = Variable<DateTime>(pushed);
    }
    map['refreshed'] = Variable<DateTime>(refreshed);
    return map;
  }

  ProjectsCompanion toCompanion(bool nullToAbsent) {
    return ProjectsCompanion(
      isPrivate: Value(isPrivate),
      author: author == null && nullToAbsent
          ? const Value.absent()
          : Value(author),
      commitDays: commitDays == null && nullToAbsent
          ? const Value.absent()
          : Value(commitDays),
      repo: Value(repo),
      branch: Value(branch),
      status: Value(status),
      openItems: Value(openItems),
      pushed: pushed == null && nullToAbsent
          ? const Value.absent()
          : Value(pushed),
      refreshed: Value(refreshed),
    );
  }

  factory Project.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return Project(
      isPrivate: serializer.fromJson<bool>(json['isPrivate']),
      author: serializer.fromJson<String?>(json['author']),
      commitDays: serializer.fromJson<String?>(json['commitDays']),
      repo: serializer.fromJson<String>(json['repo']),
      branch: serializer.fromJson<String>(json['branch']),
      status: serializer.fromJson<String>(json['status']),
      openItems: serializer.fromJson<int>(json['openItems']),
      pushed: serializer.fromJson<DateTime?>(json['pushed']),
      refreshed: serializer.fromJson<DateTime>(json['refreshed']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'isPrivate': serializer.toJson<bool>(isPrivate),
      'author': serializer.toJson<String?>(author),
      'commitDays': serializer.toJson<String?>(commitDays),
      'repo': serializer.toJson<String>(repo),
      'branch': serializer.toJson<String>(branch),
      'status': serializer.toJson<String>(status),
      'openItems': serializer.toJson<int>(openItems),
      'pushed': serializer.toJson<DateTime?>(pushed),
      'refreshed': serializer.toJson<DateTime>(refreshed),
    };
  }

  Project copyWith({
    bool? isPrivate,
    Value<String?> author = const Value.absent(),
    Value<String?> commitDays = const Value.absent(),
    String? repo,
    String? branch,
    String? status,
    int? openItems,
    Value<DateTime?> pushed = const Value.absent(),
    DateTime? refreshed,
  }) => Project(
    isPrivate: isPrivate ?? this.isPrivate,
    author: author.present ? author.value : this.author,
    commitDays: commitDays.present ? commitDays.value : this.commitDays,
    repo: repo ?? this.repo,
    branch: branch ?? this.branch,
    status: status ?? this.status,
    openItems: openItems ?? this.openItems,
    pushed: pushed.present ? pushed.value : this.pushed,
    refreshed: refreshed ?? this.refreshed,
  );
  Project copyWithCompanion(ProjectsCompanion data) {
    return Project(
      isPrivate: data.isPrivate.present ? data.isPrivate.value : this.isPrivate,
      author: data.author.present ? data.author.value : this.author,
      commitDays: data.commitDays.present
          ? data.commitDays.value
          : this.commitDays,
      repo: data.repo.present ? data.repo.value : this.repo,
      branch: data.branch.present ? data.branch.value : this.branch,
      status: data.status.present ? data.status.value : this.status,
      openItems: data.openItems.present ? data.openItems.value : this.openItems,
      pushed: data.pushed.present ? data.pushed.value : this.pushed,
      refreshed: data.refreshed.present ? data.refreshed.value : this.refreshed,
    );
  }

  @override
  String toString() {
    return (StringBuffer('Project(')
          ..write('isPrivate: $isPrivate, ')
          ..write('author: $author, ')
          ..write('commitDays: $commitDays, ')
          ..write('repo: $repo, ')
          ..write('branch: $branch, ')
          ..write('status: $status, ')
          ..write('openItems: $openItems, ')
          ..write('pushed: $pushed, ')
          ..write('refreshed: $refreshed')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    isPrivate,
    author,
    commitDays,
    repo,
    branch,
    status,
    openItems,
    pushed,
    refreshed,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is Project &&
          other.isPrivate == this.isPrivate &&
          other.author == this.author &&
          other.commitDays == this.commitDays &&
          other.repo == this.repo &&
          other.branch == this.branch &&
          other.status == this.status &&
          other.openItems == this.openItems &&
          other.pushed == this.pushed &&
          other.refreshed == this.refreshed);
}

class ProjectsCompanion extends UpdateCompanion<Project> {
  final Value<bool> isPrivate;
  final Value<String?> author;
  final Value<String?> commitDays;
  final Value<String> repo;
  final Value<String> branch;
  final Value<String> status;
  final Value<int> openItems;
  final Value<DateTime?> pushed;
  final Value<DateTime> refreshed;
  final Value<int> rowid;
  const ProjectsCompanion({
    this.isPrivate = const Value.absent(),
    this.author = const Value.absent(),
    this.commitDays = const Value.absent(),
    this.repo = const Value.absent(),
    this.branch = const Value.absent(),
    this.status = const Value.absent(),
    this.openItems = const Value.absent(),
    this.pushed = const Value.absent(),
    this.refreshed = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  ProjectsCompanion.insert({
    this.isPrivate = const Value.absent(),
    this.author = const Value.absent(),
    this.commitDays = const Value.absent(),
    required String repo,
    required String branch,
    required String status,
    required int openItems,
    this.pushed = const Value.absent(),
    required DateTime refreshed,
    this.rowid = const Value.absent(),
  }) : repo = Value(repo),
       branch = Value(branch),
       status = Value(status),
       openItems = Value(openItems),
       refreshed = Value(refreshed);
  static Insertable<Project> custom({
    Expression<bool>? isPrivate,
    Expression<String>? author,
    Expression<String>? commitDays,
    Expression<String>? repo,
    Expression<String>? branch,
    Expression<String>? status,
    Expression<int>? openItems,
    Expression<DateTime>? pushed,
    Expression<DateTime>? refreshed,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (isPrivate != null) 'is_private': isPrivate,
      if (author != null) 'author': author,
      if (commitDays != null) 'commit_days': commitDays,
      if (repo != null) 'repo': repo,
      if (branch != null) 'branch': branch,
      if (status != null) 'status': status,
      if (openItems != null) 'open_items': openItems,
      if (pushed != null) 'pushed': pushed,
      if (refreshed != null) 'refreshed': refreshed,
      if (rowid != null) 'rowid': rowid,
    });
  }

  ProjectsCompanion copyWith({
    Value<bool>? isPrivate,
    Value<String?>? author,
    Value<String?>? commitDays,
    Value<String>? repo,
    Value<String>? branch,
    Value<String>? status,
    Value<int>? openItems,
    Value<DateTime?>? pushed,
    Value<DateTime>? refreshed,
    Value<int>? rowid,
  }) {
    return ProjectsCompanion(
      isPrivate: isPrivate ?? this.isPrivate,
      author: author ?? this.author,
      commitDays: commitDays ?? this.commitDays,
      repo: repo ?? this.repo,
      branch: branch ?? this.branch,
      status: status ?? this.status,
      openItems: openItems ?? this.openItems,
      pushed: pushed ?? this.pushed,
      refreshed: refreshed ?? this.refreshed,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (isPrivate.present) {
      map['is_private'] = Variable<bool>(isPrivate.value);
    }
    if (author.present) {
      map['author'] = Variable<String>(author.value);
    }
    if (commitDays.present) {
      map['commit_days'] = Variable<String>(commitDays.value);
    }
    if (repo.present) {
      map['repo'] = Variable<String>(repo.value);
    }
    if (branch.present) {
      map['branch'] = Variable<String>(branch.value);
    }
    if (status.present) {
      map['status'] = Variable<String>(status.value);
    }
    if (openItems.present) {
      map['open_items'] = Variable<int>(openItems.value);
    }
    if (pushed.present) {
      map['pushed'] = Variable<DateTime>(pushed.value);
    }
    if (refreshed.present) {
      map['refreshed'] = Variable<DateTime>(refreshed.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('ProjectsCompanion(')
          ..write('isPrivate: $isPrivate, ')
          ..write('author: $author, ')
          ..write('commitDays: $commitDays, ')
          ..write('repo: $repo, ')
          ..write('branch: $branch, ')
          ..write('status: $status, ')
          ..write('openItems: $openItems, ')
          ..write('pushed: $pushed, ')
          ..write('refreshed: $refreshed, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$AppDatabase extends GeneratedDatabase {
  _$AppDatabase(QueryExecutor e) : super(e);
  $AppDatabaseManager get managers => $AppDatabaseManager(this);
  late final $HabitsTable habits = $HabitsTable(this);
  late final $HabitLogsTable habitLogs = $HabitLogsTable(this);
  late final $TasksTable tasks = $TasksTable(this);
  late final $ProjectsTable projects = $ProjectsTable(this);
  late final Index habitsFirstDayIdx = Index(
    'habits_first_day_idx',
    'CREATE INDEX habits_first_day_idx ON habits (first_day)',
  );
  late final Index tasksDayIdx = Index(
    'tasks_day_idx',
    'CREATE INDEX tasks_day_idx ON tasks (day)',
  );
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    habits,
    habitLogs,
    tasks,
    projects,
    habitsFirstDayIdx,
    tasksDayIdx,
  ];
  @override
  StreamQueryUpdateRules get streamUpdateRules => const StreamQueryUpdateRules([
    WritePropagation(
      on: TableUpdateQuery.onTableName(
        'habits',
        limitUpdateKind: UpdateKind.delete,
      ),
      result: [TableUpdate('habit_logs', kind: UpdateKind.delete)],
    ),
  ]);
}

typedef $$HabitsTableCreateCompanionBuilder =
    HabitsCompanion Function({
      Value<int?> weeklyGoal,
      Value<int> id,
      required String title,
      required DateTime firstDay,
      Value<int?> timeMinutes,
      Value<String> description,
      Value<int> weekdays,
      Value<double?> target,
      Value<String> unit,
      Value<bool> reminder,
    });
typedef $$HabitsTableUpdateCompanionBuilder =
    HabitsCompanion Function({
      Value<int?> weeklyGoal,
      Value<int> id,
      Value<String> title,
      Value<DateTime> firstDay,
      Value<int?> timeMinutes,
      Value<String> description,
      Value<int> weekdays,
      Value<double?> target,
      Value<String> unit,
      Value<bool> reminder,
    });

final class $$HabitsTableReferences
    extends BaseReferences<_$AppDatabase, $HabitsTable, Habit> {
  $$HabitsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static MultiTypedResultKey<$HabitLogsTable, List<HabitLog>>
  _habitLogsRefsTable(_$AppDatabase db) => MultiTypedResultKey.fromTable(
    db.habitLogs,
    aliasName: 'habits__id__habit_logs__habit',
  );

  $$HabitLogsTableProcessedTableManager get habitLogsRefs {
    final manager = $$HabitLogsTableTableManager(
      $_db,
      $_db.habitLogs,
    ).filter((f) => f.habit.id.sqlEquals($_itemColumn<int>('id')!));

    final cache = $_typedResult.readTableOrNull(_habitLogsRefsTable($_db));
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: cache),
    );
  }
}

class $$HabitsTableFilterComposer
    extends Composer<_$AppDatabase, $HabitsTable> {
  $$HabitsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get weeklyGoal => $composableBuilder(
    column: $table.weeklyGoal,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get firstDay => $composableBuilder(
    column: $table.firstDay,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get timeMinutes => $composableBuilder(
    column: $table.timeMinutes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get weekdays => $composableBuilder(
    column: $table.weekdays,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get target => $composableBuilder(
    column: $table.target,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get unit => $composableBuilder(
    column: $table.unit,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get reminder => $composableBuilder(
    column: $table.reminder,
    builder: (column) => ColumnFilters(column),
  );

  Expression<bool> habitLogsRefs(
    Expression<bool> Function($$HabitLogsTableFilterComposer f) f,
  ) {
    final $$HabitLogsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.habitLogs,
      getReferencedColumn: (t) => t.habit,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$HabitLogsTableFilterComposer(
            $db: $db,
            $table: $db.habitLogs,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$HabitsTableOrderingComposer
    extends Composer<_$AppDatabase, $HabitsTable> {
  $$HabitsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get weeklyGoal => $composableBuilder(
    column: $table.weeklyGoal,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get firstDay => $composableBuilder(
    column: $table.firstDay,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get timeMinutes => $composableBuilder(
    column: $table.timeMinutes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get weekdays => $composableBuilder(
    column: $table.weekdays,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get target => $composableBuilder(
    column: $table.target,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get unit => $composableBuilder(
    column: $table.unit,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get reminder => $composableBuilder(
    column: $table.reminder,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$HabitsTableAnnotationComposer
    extends Composer<_$AppDatabase, $HabitsTable> {
  $$HabitsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get weeklyGoal => $composableBuilder(
    column: $table.weeklyGoal,
    builder: (column) => column,
  );

  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<DateTime> get firstDay =>
      $composableBuilder(column: $table.firstDay, builder: (column) => column);

  GeneratedColumn<int> get timeMinutes => $composableBuilder(
    column: $table.timeMinutes,
    builder: (column) => column,
  );

  GeneratedColumn<String> get description => $composableBuilder(
    column: $table.description,
    builder: (column) => column,
  );

  GeneratedColumn<int> get weekdays =>
      $composableBuilder(column: $table.weekdays, builder: (column) => column);

  GeneratedColumn<double> get target =>
      $composableBuilder(column: $table.target, builder: (column) => column);

  GeneratedColumn<String> get unit =>
      $composableBuilder(column: $table.unit, builder: (column) => column);

  GeneratedColumn<bool> get reminder =>
      $composableBuilder(column: $table.reminder, builder: (column) => column);

  Expression<T> habitLogsRefs<T extends Object>(
    Expression<T> Function($$HabitLogsTableAnnotationComposer a) f,
  ) {
    final $$HabitLogsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.id,
      referencedTable: $db.habitLogs,
      getReferencedColumn: (t) => t.habit,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$HabitLogsTableAnnotationComposer(
            $db: $db,
            $table: $db.habitLogs,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return f(composer);
  }
}

class $$HabitsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $HabitsTable,
          Habit,
          $$HabitsTableFilterComposer,
          $$HabitsTableOrderingComposer,
          $$HabitsTableAnnotationComposer,
          $$HabitsTableCreateCompanionBuilder,
          $$HabitsTableUpdateCompanionBuilder,
          (Habit, $$HabitsTableReferences),
          Habit,
          PrefetchHooks Function({bool habitLogsRefs})
        > {
  $$HabitsTableTableManager(_$AppDatabase db, $HabitsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$HabitsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$HabitsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$HabitsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int?> weeklyGoal = const Value.absent(),
                Value<int> id = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<DateTime> firstDay = const Value.absent(),
                Value<int?> timeMinutes = const Value.absent(),
                Value<String> description = const Value.absent(),
                Value<int> weekdays = const Value.absent(),
                Value<double?> target = const Value.absent(),
                Value<String> unit = const Value.absent(),
                Value<bool> reminder = const Value.absent(),
              }) => HabitsCompanion(
                weeklyGoal: weeklyGoal,
                id: id,
                title: title,
                firstDay: firstDay,
                timeMinutes: timeMinutes,
                description: description,
                weekdays: weekdays,
                target: target,
                unit: unit,
                reminder: reminder,
              ),
          createCompanionCallback:
              ({
                Value<int?> weeklyGoal = const Value.absent(),
                Value<int> id = const Value.absent(),
                required String title,
                required DateTime firstDay,
                Value<int?> timeMinutes = const Value.absent(),
                Value<String> description = const Value.absent(),
                Value<int> weekdays = const Value.absent(),
                Value<double?> target = const Value.absent(),
                Value<String> unit = const Value.absent(),
                Value<bool> reminder = const Value.absent(),
              }) => HabitsCompanion.insert(
                weeklyGoal: weeklyGoal,
                id: id,
                title: title,
                firstDay: firstDay,
                timeMinutes: timeMinutes,
                description: description,
                weekdays: weekdays,
                target: target,
                unit: unit,
                reminder: reminder,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$HabitsTable, Habit>(table),
                  $$HabitsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({habitLogsRefs = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [if (habitLogsRefs) db.habitLogs],
              addJoins: null,
              getPrefetchedDataCallback: (items) async {
                return [
                  if (habitLogsRefs)
                    await $_getPrefetchedDataByColumns<
                      Habit,
                      $HabitsTable,
                      HabitLog,
                      $HabitLogsTable
                    >(
                      currentTable: table,
                      referencedTable: $$HabitsTableReferences
                          ._habitLogsRefsTable(db),
                      managerFromTypedResult: (p0) =>
                          $$HabitsTableReferences(db, table, p0).habitLogsRefs,
                      currentColumn: 'id',
                      referencedColumn: 'habit',
                      typedResults: items,
                    ),
                ];
              },
            );
          },
        ),
      );
}

typedef $$HabitsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $HabitsTable,
      Habit,
      $$HabitsTableFilterComposer,
      $$HabitsTableOrderingComposer,
      $$HabitsTableAnnotationComposer,
      $$HabitsTableCreateCompanionBuilder,
      $$HabitsTableUpdateCompanionBuilder,
      (Habit, $$HabitsTableReferences),
      Habit,
      PrefetchHooks Function({bool habitLogsRefs})
    >;
typedef $$HabitLogsTableCreateCompanionBuilder =
    HabitLogsCompanion Function({
      Value<String?> recovery,
      required int habit,
      required DateTime day,
      Value<double?> amount,
      Value<int> rowid,
    });
typedef $$HabitLogsTableUpdateCompanionBuilder =
    HabitLogsCompanion Function({
      Value<String?> recovery,
      Value<int> habit,
      Value<DateTime> day,
      Value<double?> amount,
      Value<int> rowid,
    });

final class $$HabitLogsTableReferences
    extends BaseReferences<_$AppDatabase, $HabitLogsTable, HabitLog> {
  $$HabitLogsTableReferences(super.$_db, super.$_table, super.$_typedResult);

  static $HabitsTable _habitTable(_$AppDatabase db) =>
      db.habits.createAlias('habit_logs__habit__habits__id');

  $$HabitsTableProcessedTableManager get habit {
    final $_column = $_itemColumn<int>('habit')!;

    final manager = $$HabitsTableTableManager(
      $_db,
      $_db.habits,
    ).filter((f) => f.id.sqlEquals($_column));
    final item = $_typedResult.readTableOrNull(_habitTable($_db));
    if (item == null) return manager;
    return ProcessedTableManager(
      manager.$state.copyWith(prefetchedData: [item]),
    );
  }
}

class $$HabitLogsTableFilterComposer
    extends Composer<_$AppDatabase, $HabitLogsTable> {
  $$HabitLogsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get recovery => $composableBuilder(
    column: $table.recovery,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get day => $composableBuilder(
    column: $table.day,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<double> get amount => $composableBuilder(
    column: $table.amount,
    builder: (column) => ColumnFilters(column),
  );

  $$HabitsTableFilterComposer get habit {
    final $$HabitsTableFilterComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.habit,
      referencedTable: $db.habits,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$HabitsTableFilterComposer(
            $db: $db,
            $table: $db.habits,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$HabitLogsTableOrderingComposer
    extends Composer<_$AppDatabase, $HabitLogsTable> {
  $$HabitLogsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get recovery => $composableBuilder(
    column: $table.recovery,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get day => $composableBuilder(
    column: $table.day,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<double> get amount => $composableBuilder(
    column: $table.amount,
    builder: (column) => ColumnOrderings(column),
  );

  $$HabitsTableOrderingComposer get habit {
    final $$HabitsTableOrderingComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.habit,
      referencedTable: $db.habits,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$HabitsTableOrderingComposer(
            $db: $db,
            $table: $db.habits,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$HabitLogsTableAnnotationComposer
    extends Composer<_$AppDatabase, $HabitLogsTable> {
  $$HabitLogsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get recovery =>
      $composableBuilder(column: $table.recovery, builder: (column) => column);

  GeneratedColumn<DateTime> get day =>
      $composableBuilder(column: $table.day, builder: (column) => column);

  GeneratedColumn<double> get amount =>
      $composableBuilder(column: $table.amount, builder: (column) => column);

  $$HabitsTableAnnotationComposer get habit {
    final $$HabitsTableAnnotationComposer composer = $composerBuilder(
      composer: this,
      getCurrentColumn: (t) => t.habit,
      referencedTable: $db.habits,
      getReferencedColumn: (t) => t.id,
      builder:
          (
            joinBuilder, {
            $addJoinBuilderToRootComposer,
            $removeJoinBuilderFromRootComposer,
          }) => $$HabitsTableAnnotationComposer(
            $db: $db,
            $table: $db.habits,
            $addJoinBuilderToRootComposer: $addJoinBuilderToRootComposer,
            joinBuilder: joinBuilder,
            $removeJoinBuilderFromRootComposer:
                $removeJoinBuilderFromRootComposer,
          ),
    );
    return composer;
  }
}

class $$HabitLogsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $HabitLogsTable,
          HabitLog,
          $$HabitLogsTableFilterComposer,
          $$HabitLogsTableOrderingComposer,
          $$HabitLogsTableAnnotationComposer,
          $$HabitLogsTableCreateCompanionBuilder,
          $$HabitLogsTableUpdateCompanionBuilder,
          (HabitLog, $$HabitLogsTableReferences),
          HabitLog,
          PrefetchHooks Function({bool habit})
        > {
  $$HabitLogsTableTableManager(_$AppDatabase db, $HabitLogsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$HabitLogsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$HabitLogsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$HabitLogsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String?> recovery = const Value.absent(),
                Value<int> habit = const Value.absent(),
                Value<DateTime> day = const Value.absent(),
                Value<double?> amount = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => HabitLogsCompanion(
                recovery: recovery,
                habit: habit,
                day: day,
                amount: amount,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                Value<String?> recovery = const Value.absent(),
                required int habit,
                required DateTime day,
                Value<double?> amount = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => HabitLogsCompanion.insert(
                recovery: recovery,
                habit: habit,
                day: day,
                amount: amount,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$HabitLogsTable, HabitLog>(table),
                  $$HabitLogsTableReferences(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: ({habit = false}) {
            return PrefetchHooks(
              db: db,
              explicitlyWatchedTables: [],
              addJoins:
                  <
                    T extends TableManagerState<
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic,
                      dynamic
                    >
                  >(state) {
                    if (habit) {
                      state =
                          state.withJoin(
                                currentTable: table,
                                currentColumn: table.habit,
                                referencedTable: $$HabitLogsTableReferences
                                    ._habitTable(db),
                                referencedColumn: $$HabitLogsTableReferences
                                    ._habitTable(db)
                                    .id,
                              )
                              as T;
                    }

                    return state;
                  },
              getPrefetchedDataCallback: (items) async {
                return [];
              },
            );
          },
        ),
      );
}

typedef $$HabitLogsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $HabitLogsTable,
      HabitLog,
      $$HabitLogsTableFilterComposer,
      $$HabitLogsTableOrderingComposer,
      $$HabitLogsTableAnnotationComposer,
      $$HabitLogsTableCreateCompanionBuilder,
      $$HabitLogsTableUpdateCompanionBuilder,
      (HabitLog, $$HabitLogsTableReferences),
      HabitLog,
      PrefetchHooks Function({bool habit})
    >;
typedef $$TasksTableCreateCompanionBuilder =
    TasksCompanion Function({
      Value<int?> reminderMinutes,
      Value<int> id,
      required String title,
      required DateTime day,
      Value<bool> done,
    });
typedef $$TasksTableUpdateCompanionBuilder =
    TasksCompanion Function({
      Value<int?> reminderMinutes,
      Value<int> id,
      Value<String> title,
      Value<DateTime> day,
      Value<bool> done,
    });

class $$TasksTableFilterComposer extends Composer<_$AppDatabase, $TasksTable> {
  $$TasksTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get reminderMinutes => $composableBuilder(
    column: $table.reminderMinutes,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get day => $composableBuilder(
    column: $table.day,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get done => $composableBuilder(
    column: $table.done,
    builder: (column) => ColumnFilters(column),
  );
}

class $$TasksTableOrderingComposer
    extends Composer<_$AppDatabase, $TasksTable> {
  $$TasksTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get reminderMinutes => $composableBuilder(
    column: $table.reminderMinutes,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get day => $composableBuilder(
    column: $table.day,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get done => $composableBuilder(
    column: $table.done,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$TasksTableAnnotationComposer
    extends Composer<_$AppDatabase, $TasksTable> {
  $$TasksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get reminderMinutes => $composableBuilder(
    column: $table.reminderMinutes,
    builder: (column) => column,
  );

  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<DateTime> get day =>
      $composableBuilder(column: $table.day, builder: (column) => column);

  GeneratedColumn<bool> get done =>
      $composableBuilder(column: $table.done, builder: (column) => column);
}

class $$TasksTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $TasksTable,
          Task,
          $$TasksTableFilterComposer,
          $$TasksTableOrderingComposer,
          $$TasksTableAnnotationComposer,
          $$TasksTableCreateCompanionBuilder,
          $$TasksTableUpdateCompanionBuilder,
          (Task, BaseReferences<_$AppDatabase, $TasksTable, Task>),
          Task,
          PrefetchHooks Function()
        > {
  $$TasksTableTableManager(_$AppDatabase db, $TasksTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$TasksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$TasksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$TasksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int?> reminderMinutes = const Value.absent(),
                Value<int> id = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<DateTime> day = const Value.absent(),
                Value<bool> done = const Value.absent(),
              }) => TasksCompanion(
                reminderMinutes: reminderMinutes,
                id: id,
                title: title,
                day: day,
                done: done,
              ),
          createCompanionCallback:
              ({
                Value<int?> reminderMinutes = const Value.absent(),
                Value<int> id = const Value.absent(),
                required String title,
                required DateTime day,
                Value<bool> done = const Value.absent(),
              }) => TasksCompanion.insert(
                reminderMinutes: reminderMinutes,
                id: id,
                title: title,
                day: day,
                done: done,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$TasksTable, Task>(table),
                  BaseReferences<_$AppDatabase, $TasksTable, Task>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$TasksTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $TasksTable,
      Task,
      $$TasksTableFilterComposer,
      $$TasksTableOrderingComposer,
      $$TasksTableAnnotationComposer,
      $$TasksTableCreateCompanionBuilder,
      $$TasksTableUpdateCompanionBuilder,
      (Task, BaseReferences<_$AppDatabase, $TasksTable, Task>),
      Task,
      PrefetchHooks Function()
    >;
typedef $$ProjectsTableCreateCompanionBuilder =
    ProjectsCompanion Function({
      Value<bool> isPrivate,
      Value<String?> author,
      Value<String?> commitDays,
      required String repo,
      required String branch,
      required String status,
      required int openItems,
      Value<DateTime?> pushed,
      required DateTime refreshed,
      Value<int> rowid,
    });
typedef $$ProjectsTableUpdateCompanionBuilder =
    ProjectsCompanion Function({
      Value<bool> isPrivate,
      Value<String?> author,
      Value<String?> commitDays,
      Value<String> repo,
      Value<String> branch,
      Value<String> status,
      Value<int> openItems,
      Value<DateTime?> pushed,
      Value<DateTime> refreshed,
      Value<int> rowid,
    });

class $$ProjectsTableFilterComposer
    extends Composer<_$AppDatabase, $ProjectsTable> {
  $$ProjectsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<bool> get isPrivate => $composableBuilder(
    column: $table.isPrivate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get author => $composableBuilder(
    column: $table.author,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get commitDays => $composableBuilder(
    column: $table.commitDays,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get repo => $composableBuilder(
    column: $table.repo,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get branch => $composableBuilder(
    column: $table.branch,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get openItems => $composableBuilder(
    column: $table.openItems,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get pushed => $composableBuilder(
    column: $table.pushed,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get refreshed => $composableBuilder(
    column: $table.refreshed,
    builder: (column) => ColumnFilters(column),
  );
}

class $$ProjectsTableOrderingComposer
    extends Composer<_$AppDatabase, $ProjectsTable> {
  $$ProjectsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<bool> get isPrivate => $composableBuilder(
    column: $table.isPrivate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get author => $composableBuilder(
    column: $table.author,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get commitDays => $composableBuilder(
    column: $table.commitDays,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get repo => $composableBuilder(
    column: $table.repo,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get branch => $composableBuilder(
    column: $table.branch,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get status => $composableBuilder(
    column: $table.status,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get openItems => $composableBuilder(
    column: $table.openItems,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get pushed => $composableBuilder(
    column: $table.pushed,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get refreshed => $composableBuilder(
    column: $table.refreshed,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$ProjectsTableAnnotationComposer
    extends Composer<_$AppDatabase, $ProjectsTable> {
  $$ProjectsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<bool> get isPrivate =>
      $composableBuilder(column: $table.isPrivate, builder: (column) => column);

  GeneratedColumn<String> get author =>
      $composableBuilder(column: $table.author, builder: (column) => column);

  GeneratedColumn<String> get commitDays => $composableBuilder(
    column: $table.commitDays,
    builder: (column) => column,
  );

  GeneratedColumn<String> get repo =>
      $composableBuilder(column: $table.repo, builder: (column) => column);

  GeneratedColumn<String> get branch =>
      $composableBuilder(column: $table.branch, builder: (column) => column);

  GeneratedColumn<String> get status =>
      $composableBuilder(column: $table.status, builder: (column) => column);

  GeneratedColumn<int> get openItems =>
      $composableBuilder(column: $table.openItems, builder: (column) => column);

  GeneratedColumn<DateTime> get pushed =>
      $composableBuilder(column: $table.pushed, builder: (column) => column);

  GeneratedColumn<DateTime> get refreshed =>
      $composableBuilder(column: $table.refreshed, builder: (column) => column);
}

class $$ProjectsTableTableManager
    extends
        RootTableManager<
          _$AppDatabase,
          $ProjectsTable,
          Project,
          $$ProjectsTableFilterComposer,
          $$ProjectsTableOrderingComposer,
          $$ProjectsTableAnnotationComposer,
          $$ProjectsTableCreateCompanionBuilder,
          $$ProjectsTableUpdateCompanionBuilder,
          (Project, BaseReferences<_$AppDatabase, $ProjectsTable, Project>),
          Project,
          PrefetchHooks Function()
        > {
  $$ProjectsTableTableManager(_$AppDatabase db, $ProjectsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$ProjectsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$ProjectsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$ProjectsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<bool> isPrivate = const Value.absent(),
                Value<String?> author = const Value.absent(),
                Value<String?> commitDays = const Value.absent(),
                Value<String> repo = const Value.absent(),
                Value<String> branch = const Value.absent(),
                Value<String> status = const Value.absent(),
                Value<int> openItems = const Value.absent(),
                Value<DateTime?> pushed = const Value.absent(),
                Value<DateTime> refreshed = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => ProjectsCompanion(
                isPrivate: isPrivate,
                author: author,
                commitDays: commitDays,
                repo: repo,
                branch: branch,
                status: status,
                openItems: openItems,
                pushed: pushed,
                refreshed: refreshed,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                Value<bool> isPrivate = const Value.absent(),
                Value<String?> author = const Value.absent(),
                Value<String?> commitDays = const Value.absent(),
                required String repo,
                required String branch,
                required String status,
                required int openItems,
                Value<DateTime?> pushed = const Value.absent(),
                required DateTime refreshed,
                Value<int> rowid = const Value.absent(),
              }) => ProjectsCompanion.insert(
                isPrivate: isPrivate,
                author: author,
                commitDays: commitDays,
                repo: repo,
                branch: branch,
                status: status,
                openItems: openItems,
                pushed: pushed,
                refreshed: refreshed,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$ProjectsTable, Project>(table),
                  BaseReferences<_$AppDatabase, $ProjectsTable, Project>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$ProjectsTableProcessedTableManager =
    ProcessedTableManager<
      _$AppDatabase,
      $ProjectsTable,
      Project,
      $$ProjectsTableFilterComposer,
      $$ProjectsTableOrderingComposer,
      $$ProjectsTableAnnotationComposer,
      $$ProjectsTableCreateCompanionBuilder,
      $$ProjectsTableUpdateCompanionBuilder,
      (Project, BaseReferences<_$AppDatabase, $ProjectsTable, Project>),
      Project,
      PrefetchHooks Function()
    >;

class $AppDatabaseManager {
  final _$AppDatabase _db;
  $AppDatabaseManager(this._db);
  $$HabitsTableTableManager get habits =>
      $$HabitsTableTableManager(_db, _db.habits);
  $$HabitLogsTableTableManager get habitLogs =>
      $$HabitLogsTableTableManager(_db, _db.habitLogs);
  $$TasksTableTableManager get tasks =>
      $$TasksTableTableManager(_db, _db.tasks);
  $$ProjectsTableTableManager get projects =>
      $$ProjectsTableTableManager(_db, _db.projects);
}
