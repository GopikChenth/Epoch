package com.epoch.epoch

import android.app.*
import android.content.*
import android.os.Build
import org.json.JSONObject
import java.util.Calendar
import java.util.TimeZone

class HabitReminder : BroadcastReceiver() {
    companion object {
        private const val CHANNEL = "habit_reminders"
        private fun prefs(context: Context) = context.getSharedPreferences(CHANNEL, Context.MODE_PRIVATE)

        fun enabled(context: Context): Boolean {
            val manager = context.getSystemService(NotificationManager::class.java)
            if (Build.VERSION.SDK_INT >= 26) {
                manager.createNotificationChannel(NotificationChannel(CHANNEL, "Habit reminders", NotificationManager.IMPORTANCE_DEFAULT))
                if (manager.getNotificationChannel(CHANNEL).importance == NotificationManager.IMPORTANCE_NONE) return false
            }
            return Build.VERSION.SDK_INT < 24 || manager.areNotificationsEnabled()
        }

        fun update(context: Context, args: Map<*, *>) {
            val id = (args["id"] as Number).toInt()
            val data = if (args["title"] == null) null else JSONObject(args).toString()
            prefs(context).edit().putString(id.toString(), data).apply()
            context.getSystemService(NotificationManager::class.java).cancel(id)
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
        if (!intent.hasExtra("id")) {
            prefs(context).all.forEach { (key, value) -> schedule(context, key.toInt(), value as String) }
            return
        }
        val id = intent.getIntExtra("id", -1)
        val data = prefs(context).getString(id.toString(), null) ?: return
        val once = JSONObject(data).optBoolean("once")
        if (once) prefs(context).edit().remove(id.toString()).apply()
        else schedule(context, id, data)
        if (!enabled(context)) return
        val launch = PendingIntent.getActivity(context, id, Intent(context, MainActivity::class.java),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT)
        @Suppress("DEPRECATION")
        val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(context, CHANNEL)
                      else Notification.Builder(context)
        val notification = builder.setSmallIcon(android.R.drawable.ic_popup_reminder)
            .setContentTitle(JSONObject(data).getString("title"))
            .setContentText(if (once) "Task reminder" else "Time for your habit")
            .setContentIntent(launch).setAutoCancel(true).build()
        context.getSystemService(NotificationManager::class.java).notify(id, notification)
    }
}
