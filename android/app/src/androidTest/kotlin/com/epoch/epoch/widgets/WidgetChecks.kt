package com.epoch.epoch.widgets

import android.app.Activity
import android.app.Instrumentation
import android.appwidget.AppWidgetManager
import android.content.ContextWrapper
import android.database.sqlite.SQLiteDatabase
import android.graphics.Bitmap
import android.graphics.Canvas
import android.os.Bundle
import android.view.View
import android.appwidget.AppWidgetHostView
import android.widget.TextView
import com.epoch.epoch.R
import java.io.File

// Run with adb shell am instrument -w com.epoch.epoch.test/com.epoch.epoch.widgets.WidgetChecks
class WidgetChecks : Instrumentation() {
    override fun onCreate(arguments: Bundle?) { super.onCreate(arguments); start() }

    override fun onStart() {
        val result = runCatching { verify() }
        val message = result.exceptionOrNull()?.stackTraceToString() ?: "All eight widgets and daily actions passed"
        finish(if (result.isSuccess) Activity.RESULT_OK else Activity.RESULT_CANCELED,
            Bundle().apply { putString("stream", message) })
    }

    private fun verify() {
        val c = object : ContextWrapper(targetContext) {
            override fun getFilesDir() = File(cacheDir, "widget-test")
            override fun getSharedPreferences(name: String, mode: Int) =
                super.getSharedPreferences("test-" + name, mode)
        }
        val folder = File(c.filesDir, "Epoch").apply { mkdirs() }
        val file = File(folder, "epoch.sqlite")
        SQLiteDatabase.deleteDatabase(file)
        val day = today()
        prefs(c).edit().clear().putBoolean("locked", false).putBoolean("gym", true).commit()
        SQLiteDatabase.openOrCreateDatabase(file, null).use { db ->
            db.version = 16
            db.execSQL("CREATE TABLE habits(id,title,target,first_day INTEGER,weekly_goal,weekdays INTEGER)")
            db.execSQL("CREATE TABLE habit_logs(habit INTEGER,day INTEGER,amount,recovery,PRIMARY KEY(habit,day))")
            db.execSQL("CREATE TABLE tasks(id INTEGER,title,done INTEGER,reminder_minutes,day INTEGER)")
            db.execSQL("CREATE TABLE gym_plans(day,name,routine_id,exercises,exercise_marks)")
            db.execSQL("CREATE TABLE gym_sets(day,exercise)")
            db.execSQL("CREATE TABLE projects(archived,commit_days)")
            db.execSQL("INSERT INTO habits VALUES(1,'Reading',NULL,$day,NULL,127),(2,'Water',4,$day,2,0),(3,'Rest',NULL,$day,NULL,0)")
            db.execSQL("INSERT INTO tasks VALUES(1,'Study',0,NULL,$day),(2,'Walk',0,540,$day),(3,'Future',0,NULL,${day+DAY})")
            db.execSQL("""INSERT INTO gym_plans VALUES('${iso(day)}','Push day',1,'["Press","Triceps"]',NULL)""")
            db.execSQL("INSERT INTO gym_sets VALUES('${iso(day)}','press')")
            db.execSQL("""INSERT INTO projects VALUES(0,'{"days":["${iso(day)}"]}')""")
        }
        fun load(k: Kind) = WidgetData.access(c) { WidgetData.load(it, k, day) }
        val habits = load(Kind.HABITS)
        check(habits.rows.size == 2)
        val token = habits.rows.first().token
        WidgetData.apply(c, Kind.HABITS, day-DAY, token)
        check(load(Kind.HABITS).done == 0)
        WidgetData.apply(c, Kind.HABITS, day, token)
        WidgetData.apply(c, Kind.HABITS, day, token)
        check(load(Kind.HABITS).done == 1)
        WidgetData.apply(c, Kind.HABITS, day, habits.rows.last().token)
        check(load(Kind.HABITS).rows.last().amount == 1.0)
        val tasks = load(Kind.TASKS)
        check(tasks.rows.size == 2 && tasks.rows.first().name == "Walk")
        WidgetData.apply(c, Kind.TASKS, day, tasks.rows.last().token)
        check(load(Kind.TASKS).done == 1)
        val gym = load(Kind.GYM)
        check(gym.done == 1)
        WidgetData.apply(c, Kind.GYM, day, gym.rows.last().token)
        check(load(Kind.GYM).done == 2)
        check(load(Kind.GITHUB).streak(day) == 1)
        val installed = AppWidgetManager.getInstance(c).installedProviders.map { it.provider.className }
        check(providers.all { it.name in installed })
        val boards = Kind.values().map { load(it) }
        var failure: Throwable? = null
        runOnMainSync {
            try {
                val bitmap = Bitmap.createBitmap(680, 264, Bitmap.Config.ARGB_8888)
                val canvas = Canvas(bitmap)
                for ((i, board) in boards.withIndex()) {
                    val sample = if (i == 2) Board("GitHub", levels = (0..69).associate { day-it*DAY to it%5 }) else board
                    for (small in listOf(true, false)) {
                        val root = AppWidgetHostView(c)
                        val v = render(c, i, Kind.values()[i], small, day, sample).apply(c, root)
                        val height = if (small) 72 else 160
                        v.measure(View.MeasureSpec.makeMeasureSpec(156, View.MeasureSpec.EXACTLY),
                            View.MeasureSpec.makeMeasureSpec(height, View.MeasureSpec.EXACTLY))
                        v.layout(0, 0, 156, height)
                        check(v.findViewById<TextView>(R.id.heading).text.isNotEmpty())
                        canvas.save()
                        canvas.translate(6f + i*170, if (small) 6f else 90f)
                        v.draw(canvas)
                        canvas.restore()
                    }
                }
                File(c.cacheDir,"widgets.png").outputStream().use { bitmap.compress(Bitmap.CompressFormat.PNG,100,it) }
            } catch (error: Throwable) { failure = error }
        }
        failure?.let { throw it }
        prefs(c).edit().putBoolean("locked", true).commit()
        check(Widgets.snapshot(c, Kind.TASKS, day).rows.isEmpty())
        WidgetData.apply(c, Kind.HABITS, day, load(Kind.HABITS).rows.first().token)
        check(load(Kind.HABITS).done == 1)
        SQLiteDatabase.deleteDatabase(file)
    }
}
