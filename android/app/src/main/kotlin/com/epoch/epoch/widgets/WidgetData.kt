package com.epoch.epoch.widgets

import android.content.Context
import android.database.sqlite.SQLiteDatabase
import android.text.format.DateFormat
import com.epoch.epoch.HabitReminder
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.text.SimpleDateFormat
import java.util.*

internal const val DAY = 86400L
internal fun today(now: Calendar = Calendar.getInstance()): Long =
    Calendar.getInstance(TimeZone.getTimeZone("UTC")).apply {
        clear()
        set(now.get(Calendar.YEAR), now.get(Calendar.MONTH), now.get(Calendar.DAY_OF_MONTH))
    }.timeInMillis / 1000

internal fun iso(day: Long) = SimpleDateFormat("yyyy-MM-dd", Locale.US).apply {
    timeZone = TimeZone.getTimeZone("UTC")
}.format(Date(day * 1000))

internal enum class Kind(val label: String, val action: String) {
    HABITS("Habits", "epoch.habits"), TASKS("Tasks", "epoch.tasks"),
    GITHUB("GitHub", "epoch.github"), GYM("Gym", "epoch.gym")
}

internal data class Entry(
    val id: Int, val name: String, val done: Boolean,
    val minutes: Int? = null, val goal: Double? = null, val amount: Double = 0.0,
    val routine: Int? = null
) {
    val token get() = hashCode().toString()
    val increment get() = goal != null && !done
    fun detail(context: Context): String {
        if (minutes != null) return DateFormat.getTimeFormat(context).format(Calendar.getInstance().apply {
            set(Calendar.HOUR_OF_DAY, minutes / 60)
            set(Calendar.MINUTE, minutes % 60)
        }.time)
        fun qty(n: Double) = n.toString().removeSuffix(".0")
        return if (goal != null) qty(amount) + "/" + qty(goal) else ""
    }
}

internal data class Board(
    val title: String, val rows: List<Entry> = emptyList(),
    val levels: Map<Long, Int> = emptyMap(), val message: String? = null
) {
    val done get() = rows.count { it.done }
    fun streak(day: Long): Int {
        var cursor = if (day in levels) day else day - DAY
        var count = 0
        while (cursor in levels) { count++; cursor -= DAY }
        return count
    }
}

internal object WidgetData {
    fun <T> access(context: Context, write: Boolean = false, read: (SQLiteDatabase) -> T): T {
        val file = File(context.filesDir, "Epoch/epoch.sqlite")
        check(file.isFile)
        val mode = if (write) SQLiteDatabase.OPEN_READWRITE else SQLiteDatabase.OPEN_READONLY
        return SQLiteDatabase.openDatabase(file.path, null, mode).use { db ->
            check(db.version >= 16)
            read(db)
        }
    }

    fun load(db: SQLiteDatabase, kind: Kind, day: Long): Board = when (kind) {
        Kind.HABITS -> {
            val bit = 1 shl ((day / DAY + 3) % 7).toInt()
            val rows = mutableListOf<Entry>()
            db.rawQuery("""SELECT h.id,h.title,h.target,l.habit,l.amount FROM habits h
                LEFT JOIN habit_logs l ON h.id=l.habit AND l.day=?
                WHERE h.first_day<=? AND (h.weekly_goal IS NOT NULL OR (h.weekdays & ?) != 0)
                AND l.recovery IS NULL ORDER BY h.id""",
                arrayOf("$day", "$day", "$bit")).use { c ->
                while (c.moveToNext()) {
                    val goal = if (c.isNull(2)) null else c.getDouble(2)
                    val amount = if (c.isNull(4)) 0.0 else c.getDouble(4)
                    val done = !c.isNull(3) && (goal == null || c.isNull(4) || amount >= goal)
                    rows.add(Entry(c.getInt(0), c.getString(1), done, goal = goal,
                        amount = if (done && c.isNull(4)) goal ?: 0.0 else amount))
                }
            }
            Board("Habits", rows, message = if (rows.isEmpty()) "No habits today" else null)
        }
        Kind.TASKS -> {
            val rows = mutableListOf<Entry>()
            db.rawQuery("""SELECT id,title,done,reminder_minutes FROM tasks WHERE day=?
                ORDER BY done,reminder_minutes IS NULL,reminder_minutes,id""", arrayOf("$day")).use { c ->
                while (c.moveToNext()) rows.add(Entry(c.getInt(0), c.getString(1),
                    c.getInt(2) != 0, if (c.isNull(3)) null else c.getInt(3)))
            }
            Board("Tasks", rows, message = if (rows.isEmpty()) "No tasks today" else null)
        }
        Kind.GYM -> gym(db, iso(day))
        Kind.GITHUB -> tracked(db)
    }

    private fun gym(db: SQLiteDatabase, date: String): Board {
        val sets = mutableSetOf<String>()
        db.rawQuery("SELECT exercise FROM gym_sets WHERE day=?", arrayOf(date)).use { c ->
            while (c.moveToNext()) sets.add(c.getString(0).trim().lowercase())
        }
        db.rawQuery("SELECT name,routine_id,exercises,exercise_marks FROM gym_plans WHERE day=?",
            arrayOf(date)).use { c ->
            if (!c.moveToFirst()) return Board("Gym", message = "Rest day")
            val marks = JSONObject(c.getString(3) ?: "{}")
            val names = JSONArray(c.getString(2))
            return Board(c.getString(0), List(names.length()) { index ->
                val name = names.getString(index)
                val key = name.trim().lowercase()
                Entry(index, name, marks.optBoolean(key, key in sets), routine = c.getInt(1))
            })
        }
    }

    private fun tracked(db: SQLiteDatabase): Board {
        val levels = mutableMapOf<Long, Int>()
        val format = SimpleDateFormat("yyyy-MM-dd", Locale.US).apply { timeZone = TimeZone.getTimeZone("UTC") }
        var available = false
        db.rawQuery("SELECT commit_days FROM projects WHERE COALESCE(archived,0)=0 AND commit_days IS NOT NULL", null).use { c ->
            while (c.moveToNext()) {
                val days = JSONObject(c.getString(0)).optJSONArray("days") ?: continue
                available = true
                for (i in 0 until days.length()) {
                    val d = (format.parse(days.getString(i).take(10))?.time ?: continue) / 1000
                    levels[d] = ((levels[d] ?: 0) + 1).coerceAtMost(4)
                }
            }
        }
        return Board("Branches", levels = levels, message = if (available) null else "Sync GitHub")
    }

    fun apply(context: Context, kind: Kind, day: Long, token: String) {
        if (day != today() || kind == Kind.GITHUB || locked(context)) return
        val saved = access(context, true) { db ->
            db.beginTransaction()
            try {
                val row = load(db, kind, day).rows.singleOrNull { it.token == token }
                if (row == null || day != today() || locked(context)) return@access null
                when (kind) {
                    Kind.TASKS -> db.execSQL("UPDATE tasks SET done=1-done WHERE id=? AND day=?", arrayOf<Any>(row.id, day))
                    Kind.HABITS -> {
                        if (row.done && row.goal != null) return@access null
                        if (row.done) db.execSQL("DELETE FROM habit_logs WHERE habit=? AND day=?", arrayOf<Any>(row.id, day))
                        else db.execSQL("INSERT OR REPLACE INTO habit_logs(habit,day,amount) VALUES(?,?,?)",
                            arrayOf<Any?>(row.id, day, if (row.increment) row.amount + 1 else null))
                    }
                    Kind.GYM -> {
                        val date = iso(day)
                        val marks = db.rawQuery("SELECT exercise_marks FROM gym_plans WHERE day=?", arrayOf(date)).use {
                            it.moveToFirst()
                            JSONObject(it.getString(0) ?: "{}")
                        }
                        marks.put(row.name.trim().lowercase(), !row.done)
                        db.execSQL("UPDATE gym_plans SET exercise_marks=? WHERE day=?", arrayOf(marks.toString(), date))
                    }
                    else -> return@access null
                }
                db.setTransactionSuccessful()
                row
            } finally { db.endTransaction() }
        } ?: return
        if (kind == Kind.TASKS && saved.minutes != null) {
            val args = mutableMapOf<String, Any>("id" to -saved.id)
            if (saved.done) args.putAll(mapOf("once" to true, "title" to saved.name,
                "start" to day * 1000, "minutes" to saved.minutes))
            HabitReminder.update(context, args)
        }
        if (kind == Kind.HABITS && !saved.done && (saved.goal == null || saved.amount + 1 >= saved.goal)) {
            context.getSystemService(android.app.NotificationManager::class.java).cancel(saved.id)
        }
        android.os.Handler(context.mainLooper).post { HabitReminder.onChanged?.invoke() }
    }
}
