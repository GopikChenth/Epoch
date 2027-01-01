package com.epoch.epoch

import android.app.*
import android.content.*
import android.os.Build
import android.database.sqlite.SQLiteDatabase
import org.json.JSONObject
import java.util.Calendar
import java.util.TimeZone

class HabitReminder : BroadcastReceiver() {
    companion object {
        private val worker = java.util.concurrent.Executors.newSingleThreadExecutor()
        var onChanged: (() -> Unit)? = null
        private fun action(context: Context, id: Int, name: String, day: Long): PendingIntent =
            PendingIntent.getBroadcast(context, id,
                Intent(context, HabitReminder::class.java).setAction(name)
                    .putExtra("id", id).putExtra("day", day),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        const val CHANNEL = "habit_reminders"
        private fun prefs(context: Context) = context.getSharedPreferences(CHANNEL, Context.MODE_PRIVATE)

        fun enabled(context: Context): Boolean {
            val manager = context.getSystemService(NotificationManager::class.java)
            if (Build.VERSION.SDK_INT >= 26) {
                manager.createNotificationChannel(NotificationChannel(CHANNEL, "Epoch reminders", NotificationManager.IMPORTANCE_DEFAULT))
                if (manager.getNotificationChannel(CHANNEL).importance == NotificationManager.IMPORTANCE_NONE) return false
            }
            return Build.VERSION.SDK_INT < 24 || manager.areNotificationsEnabled()
        }

        fun clearAll(context: Context) {
            prefs(context).all.keys.forEach { key -> update(context, mapOf("id" to key.toInt())) }
            context.getSystemService(NotificationManager::class.java).cancelAll()
        }

        fun update(context: Context, args: Map<*, *>) {
            val id = (args["id"] as Number).toInt()
            val data = if (args["title"] == null) null else JSONObject(args).toString()
            prefs(context).edit().putString(id.toString(), data).apply()
            context.getSystemService(NotificationManager::class.java).cancel(id)
            context.getSystemService(AlarmManager::class.java).cancel(action(context,id,"later",0))
            schedule(context, id, data)
        }

        private fun schedule(context: Context, id: Int, data: String?) {
            val alarms = context.getSystemService(AlarmManager::class.java)
            val intent = Intent(context, HabitReminder::class.java).putExtra("id", id)
            val operation = PendingIntent.getBroadcast(context, id, intent,
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
            alarms.cancel(operation)
            val spec = JSONObject(data ?: return)
            val now = System.currentTimeMillis()
            val date = Calendar.getInstance()
            // Drift encodes a calendar date at UTC midnight. Rebuild it in local time.
            val start = Calendar.getInstance(TimeZone.getTimeZone("UTC")).apply {
                timeInMillis = spec.getLong("start")
            }
            val once = spec.optBoolean("once")
            if (once || start.timeInMillis > now - 86400000L) {
                date.set(start.get(Calendar.YEAR), start.get(Calendar.MONTH), start.get(Calendar.DAY_OF_MONTH))
            }
            val minutes = spec.getInt("minutes")
            repeat(10) {
                date.set(Calendar.HOUR_OF_DAY, minutes / 60)
                date.set(Calendar.MINUTE, minutes % 60)
                date.set(Calendar.SECOND, 0)
                date.set(Calendar.MILLISECOND, 0)
                val weekday = (date.get(Calendar.DAY_OF_WEEK) + 5) % 7
                if (date.timeInMillis > now && (once || (spec.getInt("days") and (1 shl weekday)) != 0)) {
                    alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, date.timeInMillis, operation)
                    return
                }
                if (once) {
                    prefs(context).edit().remove(id.toString()).apply()
                    return
                }
                date.add(Calendar.DAY_OF_MONTH, 1)
            }
        }
    }

    override fun onReceive(context: Context, intent: Intent) {
        val pending = goAsync()
        worker.execute {
            try { handle(context, intent) }
            catch (e: android.database.SQLException) {
                android.util.Log.w("Epoch","Unable to access habit log",e)
            } finally { pending.finish() }
        }
    }

    private fun handle(context: Context, intent: Intent) {
        if (!intent.hasExtra("id")) {
            prefs(context).all.forEach { (key, value) -> schedule(context, key.toInt(), value as String) }
            return
        }
        val id = intent.getIntExtra("id", -1)
        val data = prefs(context).getString(id.toString(), null) ?: return
        val once = JSONObject(data).optBoolean("once")
        if (once) prefs(context).edit().remove(id.toString()).apply()
        else if (!intent.hasExtra("day")) schedule(context, id, data)
        val manager = context.getSystemService(NotificationManager::class.java)
        val now = Calendar.getInstance()
        val day = Calendar.getInstance(TimeZone.getTimeZone("UTC")).apply {
            clear()
            set(now.get(Calendar.YEAR), now.get(Calendar.MONTH), now.get(Calendar.DAY_OF_MONTH))
        }.timeInMillis / 1000
        var target: Double? = null
        var amount = 0.0
        if (!once) {
            if (intent.getLongExtra("day",day) != day) {
                manager.cancel(id)
                return
            }
            val monday = day - ((now.get(Calendar.DAY_OF_WEEK)+5)%7)*86400L
            val path = java.io.File(context.filesDir,"Epoch/epoch.sqlite")
            if (!path.exists()) return
            SQLiteDatabase.openDatabase(path.path,null,SQLiteDatabase.OPEN_READWRITE).use { db ->
                db.beginTransaction()
                try {
                    val migrated = db.version >= 7
                    val recovery = if (migrated) "l.recovery" else "NULL"
                    val goal = if (migrated) "h.weekly_goal" else "NULL"
                    val sql = """SELECT h.target,$goal,l.day,l.amount,$recovery
                        FROM habits h LEFT JOIN habit_logs l ON l.habit=h.id AND l.day BETWEEN ? AND ?
                        WHERE h.id=? AND h.reminder=1"""
                    var weekly = 0
                    var completed = 0
                    db.rawQuery(sql,arrayOf("$monday","$day","$id")).use { rows ->
                        if (!rows.moveToFirst()) return
                        target = if (rows.isNull(0)) null else rows.getDouble(0)
                        weekly = rows.getInt(1)
                        do {
                            if (rows.isNull(2)) continue
                            val today = rows.getLong(2)==day
                            val done = target==null || rows.isNull(3) || rows.getDouble(3)>=target!!
                            if (today && (done || !rows.isNull(4))) {
                                manager.cancel(id)
                                return
                            }
                            if (done && rows.isNull(4)) completed++
                            if (today) amount = rows.getDouble(3)
                        } while (rows.moveToNext())
                    }
                    if (weekly>0 && completed>=weekly) {
                        manager.cancel(id)
                        return
                    }
                    if (intent.action=="done" || intent.action=="increment") {
                        amount = if (intent.action=="increment") amount+1 else target ?: 1.0
                        db.execSQL("INSERT OR REPLACE INTO habit_logs(habit,day,amount) VALUES(?,?,?)",
                            arrayOf<Any?>(id,day,if(target==null) null else amount))
                        db.setTransactionSuccessful()
                    }
                } finally { db.endTransaction() }
            }
            if (intent.action=="done" || intent.action=="increment") {
                android.os.Handler(context.mainLooper).post { onChanged?.invoke() }
                com.epoch.epoch.widgets.Widgets.refresh(context)
                if (target==null || amount>=target!!) {
                    manager.cancel(id)
                    return
                }
            }
            if (intent.action=="snooze") {
                context.getSystemService(AlarmManager::class.java).setAndAllowWhileIdle(
                    AlarmManager.RTC_WAKEUP,System.currentTimeMillis()+600000L,action(context,id,"later",day))
                manager.cancel(id)
                return
            }
        }
        if (!enabled(context)) return
        val launch = PendingIntent.getActivity(context, id, Intent(context, MainActivity::class.java),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        @Suppress("DEPRECATION")
        val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(context, CHANNEL)
                      else Notification.Builder(context)
        if (!once) {
            if (target==null) builder.addAction(0,"Mark done",action(context,id,"done",day))
            else builder.addAction(0,"+1",action(context,id,"increment",day))
            builder.addAction(0,"Snooze 10 min",action(context,id,"snooze",day))
            builder.setOnlyAlertOnce(true)
        }
        val notification = builder.setSmallIcon(android.R.drawable.ic_popup_reminder)
            .setContentTitle(JSONObject(data).getString("title"))
            .setContentText(if (once) "Task reminder" else if(target!=null) "$amount / $target" else "Time for your habit")
            .setContentIntent(launch).setAutoCancel(true).build()
        context.getSystemService(NotificationManager::class.java).notify(id, notification)
    }
}
