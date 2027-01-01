package com.epoch.epoch.widgets

import android.app.*
import android.appwidget.*
import android.content.*
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.widget.*
import com.epoch.epoch.MainActivity
import java.util.Calendar
import java.util.concurrent.Executors

class HabitsShort : EpochWidget()
class HabitsSquare : EpochWidget()
class TasksShort : EpochWidget()
class TasksSquare : EpochWidget()
class GitHubShort : EpochWidget()
class GitHubSquare : EpochWidget()
class GymShort : EpochWidget()
class GymSquare : EpochWidget()

internal val providers = listOf(
    HabitsShort::class.java, HabitsSquare::class.java,
    TasksShort::class.java, TasksSquare::class.java,
    GitHubShort::class.java, GitHubSquare::class.java,
    GymShort::class.java, GymSquare::class.java
)
internal fun prefs(c: Context) = c.getSharedPreferences("epoch_widgets", Context.MODE_PRIVATE)
internal fun locked(c: Context) = prefs(c).getBoolean("locked", true)
private val executor = Executors.newSingleThreadExecutor()
private const val CHANGE = "com.epoch.epoch.WIDGET_CHANGE"
private const val MIDNIGHT = "com.epoch.epoch.WIDGET_MIDNIGHT"

internal fun open(c: Context, action: String): PendingIntent = PendingIntent.getActivity(
    c, 0, Intent(c, MainActivity::class.java).setAction(action)
        .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP),
    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)

internal fun change(c: Context, id: Int, day: Long, row: Entry? = null): PendingIntent {
    val intent = Intent(c, WidgetEvents::class.java).setAction(CHANGE)
        .setData(Uri.parse("epoch://widget/$id/$day/" + (row?.token ?: "list")))
        .putExtra("widget", id).putExtra("day", day)
    if (row != null) intent.putExtra("token", row.token)
    val flags = when {
        row != null -> PendingIntent.FLAG_IMMUTABLE
        Build.VERSION.SDK_INT >= 31 -> PendingIntent.FLAG_MUTABLE
        else -> 0
    }
    return PendingIntent.getBroadcast(c, id, intent, flags or PendingIntent.FLAG_UPDATE_CURRENT)
}

open class EpochWidget : AppWidgetProvider() {
    override fun onUpdate(c: Context, m: AppWidgetManager, ids: IntArray) = request(c)
    override fun onDisabled(c: Context) = request(c)
    override fun onAppWidgetOptionsChanged(c: Context, m: AppWidgetManager, id: Int, options: Bundle) = request(c)
    private fun request(c: Context) {
        val pending = goAsync()
        Widgets.refresh(c) { pending?.finish() }
    }
}

class WidgetEvents : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val pending = goAsync()
        Widgets.refresh(context, intent) { pending.finish() }
    }
}

object Widgets {
    fun refresh(context: Context, event: Intent? = null, finished: () -> Unit = {}) {
        val c = context.applicationContext
        executor.execute {
            try {
                val manager = AppWidgetManager.getInstance(c)
                val boards = mutableMapOf<Kind, Board>()
                var active = false
                for ((index, provider) in providers.withIndex()) {
                    val ids = manager.getAppWidgetIds(ComponentName(c, provider))
                    if (ids.isEmpty()) continue
                    active = true
                    val kind = Kind.values()[index / 2]
                    val day = today()
                    if (event?.action == CHANGE && event.getIntExtra("widget", -1) in ids) {
                        val token = event.getStringExtra("token")
                        if (token != null) runCatching {
                            WidgetData.apply(c, kind, event.getLongExtra("day", -1), token)
                        }.onFailure { android.util.Log.w("Epoch", "Widget action failed", it) }
                        boards.remove(kind)
                    }
                    val board = boards.getOrPut(kind) { snapshot(c, kind, day) }
                    for (id in ids) runCatching {
                        manager.updateAppWidget(id, render(c, id, kind, index % 2 == 0, day, board))
                        if (Build.VERSION.SDK_INT < 31) manager.notifyAppWidgetViewDataChanged(id, com.epoch.epoch.R.id.entries)
                    }.onFailure { android.util.Log.w("Epoch", "Widget update failed", it) }
                }
                val alarm = c.getSystemService(AlarmManager::class.java)
                val op = PendingIntent.getBroadcast(c, 0, Intent(c, WidgetEvents::class.java).setAction(MIDNIGHT),
                    PendingIntent.FLAG_IMMUTABLE)
                if (active) {
                    val next = Calendar.getInstance().apply {
                        add(Calendar.DAY_OF_MONTH, 1)
                        set(Calendar.HOUR_OF_DAY, 0)
                        set(Calendar.MINUTE, 0)
                        set(Calendar.SECOND, 0)
                        set(Calendar.MILLISECOND, 0)
                    }
                    alarm.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, next.timeInMillis, op)
                } else alarm.cancel(op)
            } finally { finished() }
        }
    }

    internal fun snapshot(c: Context, kind: Kind, day: Long): Board {
        if (locked(c)) return Board("Epoch", message = "Open to unlock")
        if (kind == Kind.GYM && !prefs(c).getBoolean("gym", false))
            return Board("Gym", message = "Enable gym tracking")
        if (kind == Kind.GITHUB) {
            val cached = prefs(c).getString("levels", null)
            if (cached != null) {
                val json = org.json.JSONObject(cached)
                val levels = json.keys().asSequence().associate { it.toLong() to json.getInt(it) }
                return Board(if (prefs(c).getBoolean("branches", false)) "Branches" else "GitHub", levels = levels)
            }
        }
        return runCatching { WidgetData.access(c) { WidgetData.load(it, kind, day) } }
            .getOrElse { Board(kind.label, message = "Open Epoch") }
    }
}

// Android 11 and older request collection rows through a bound service.
class WidgetRows : RemoteViewsService() {
    override fun onGetViewFactory(intent: Intent): RemoteViewsFactory {
        val kind = Kind.valueOf(intent.getStringExtra("kind")!!)
        val day = intent.getLongExtra("day", -1)
        return object : RemoteViewsFactory {
            private var rows = emptyList<Entry>()
            override fun onCreate() = onDataSetChanged()
            override fun onDataSetChanged() {
                rows = if (day == today()) Widgets.snapshot(applicationContext, kind, day).rows else emptyList()
            }
            override fun getCount() = rows.size
            override fun getItemId(position: Int) = position.toLong()
            override fun getViewAt(position: Int) = if (locked(applicationContext)) null else
                rows.getOrNull(position)?.let { entryView(applicationContext, it, Palette(applicationContext)) }
            override fun getLoadingView(): RemoteViews? = null
            override fun getViewTypeCount() = 1
            override fun hasStableIds() = false
            override fun onDestroy() { rows = emptyList() }
        }
    }
}
