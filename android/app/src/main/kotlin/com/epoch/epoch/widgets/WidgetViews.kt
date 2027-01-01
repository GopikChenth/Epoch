package com.epoch.epoch.widgets

import android.content.Context
import android.appwidget.AppWidgetManager
import android.util.TypedValue
import android.content.Intent
import android.content.res.Configuration
import android.graphics.*
import android.net.Uri
import android.os.Build
import android.view.View
import android.widget.RemoteViews
import com.epoch.epoch.R

internal class Palette(c: Context) {
    private val settings = prefs(c)
    private val dark = when (settings.getString("mode", "system")) {
        "amoled", "dark" -> true
        "light" -> false
        else -> c.resources.configuration.uiMode and Configuration.UI_MODE_NIGHT_MASK == Configuration.UI_MODE_NIGHT_YES
    }
    private val wallpaper = Build.VERSION.SDK_INT >= 31 && settings.getBoolean("dynamic", true)
    val accent = if (wallpaper) c.getColor(if (dark) android.R.color.system_accent1_200 else android.R.color.system_accent1_700)
        else settings.getInt(if (dark) "dark" else "light", if (dark) 0xffcfbcff.toInt() else 0xff6440a4.toInt())
    val ink = if (dark) Color.WHITE else 0xff201f24.toInt()
    val base = if (settings.getString("mode", "") == "amoled") Color.BLACK
        else mix(if (dark) 0xff16151a.toInt() else Color.WHITE, accent, 0.08f)
    val muted = mix(base, ink, .74f)
    val track = mix(base, ink, .12f)
    val scale = listOf(track, mix(base, accent, .42f), mix(base, accent, .62f), mix(base, accent, .82f), accent)
}

private fun mix(a: Int, b: Int, ratio: Float): Int {
    fun blend(x: Int, y: Int) = (x + ratio * (y - x)).toInt()
    return Color.rgb(blend(Color.red(a), Color.red(b)), blend(Color.green(a), Color.green(b)),
        blend(Color.blue(a), Color.blue(b)))
}

private fun picture(width: Int, height: Int, draw: Canvas.(Paint) -> Unit): Bitmap =
    Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888).also {
        Canvas(it).draw(Paint(Paint.ANTI_ALIAS_FLAG))
    }

private fun ring(board: Board, p: Palette) = picture(120, 120) { paint ->
    paint.style = Paint.Style.STROKE
    paint.strokeWidth = 13f
    paint.strokeCap = Paint.Cap.ROUND
    paint.color = p.track
    drawCircle(60f, 60f, 51f, paint)
    val percentage = board.done * 100 / board.rows.size.coerceAtLeast(1)
    paint.color = p.accent
    drawArc(9f, 9f, 111f, 111f, -90f, percentage * 3.6f, false, paint)
    paint.style = Paint.Style.FILL
    paint.textAlign = Paint.Align.CENTER
    paint.textSize = 29f
    paint.isFakeBoldText = true
    drawText("$percentage%", 60f, 70f, paint)
}

private fun heatmap(board: Board, p: Palette, day: Long, small: Boolean): Bitmap {
    val columns = if (small) 7 else 10
    val rows = if (small) 1 else 7
    // Profile weeks begin on Sunday, and future cells stay blank.
    val first = if (small) day - 6 * DAY else day - ((day / DAY + 4) % 7 + 63) * DAY
    return picture(columns * 32, rows * 32) { paint ->
        repeat(columns) { x ->
            repeat(rows) { y ->
                val date = first + (x * rows + y) * DAY
                if (date <= day) {
                    paint.color = p.scale[(board.levels[date] ?: 0).coerceIn(0, 4)]
                    val l = x * 32f
                    val t = y * 32f
                    drawRoundRect(l + 3, t + 3, l + 29, t + 29, 7f, 7f, paint)
                }
            }
        }
    }
}

private fun RemoteViews.show(id: Int, visible: Boolean = true) =
    setViewVisibility(id, if (visible) View.VISIBLE else View.GONE)

private fun RemoteViews.text(id: Int, value: String, color: Int) {
    show(id, value.isNotEmpty())
    setTextViewText(id, value)
    setTextColor(id, color)
}

internal fun entryView(c: Context, row: Entry, p: Palette) =
    RemoteViews(c.packageName, R.layout.epoch_entry).apply {
        val symbol = if (row.done) "✓" else if (row.increment) "+" else "○"
        text(R.id.check, symbol, p.accent)
        text(R.id.name, row.name.take(100), if (row.done) p.muted else p.ink)
        text(R.id.detail, row.detail(c), p.accent)
        val action = when {
            row.done && row.goal != null -> "Goal reached"
            row.done -> "Undo completion"
            row.increment -> "Add one"
            else -> "Mark done"
        }
        setContentDescription(R.id.entry, "$action, " + row.name + " " + row.detail(c))
        setOnClickFillInIntent(R.id.entry, Intent().putExtra("token", row.token))
    }

internal fun render(c: Context, id: Int, kind: Kind, small: Boolean, day: Long, board: Board): RemoteViews {
    if (locked(c)) return RemoteViews(c.packageName, R.layout.epoch_initial).apply {
        setTextViewText(R.id.locked_label, "Unlock Epoch")
        setOnClickPendingIntent(R.id.locked_label, open(c, "epoch.unlock"))
    }
    val p = Palette(c)
    val view = RemoteViews(c.packageName, R.layout.epoch_widget)
    with(view) {
        val height = if (small) 144 else 288
        setImageViewBitmap(R.id.surface, picture(288, height) { paint ->
            paint.color = p.base
            drawRoundRect(0f, 0f, 288f, height.toFloat(), 48f, 48f, paint)
        })
        val width = AppWidgetManager.getInstance(c).getAppWidgetOptions(id)
            .getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH)
        val narrow = width in 1..139
        val unit = c.resources.displayMetrics.density
        val side = ((if (narrow) 8 else 12) * unit).toInt()
        val edge = (4 * unit).toInt()
        setViewPadding(R.id.widget_content, side, edge, side, edge)
        setTextViewTextSize(R.id.heading, TypedValue.COMPLEX_UNIT_SP, if (narrow) 13f else 14f)
        setOnClickPendingIntent(R.id.board, open(c, kind.action))
        setOnClickPendingIntent(R.id.texts, open(c, kind.action))
        setContentDescription(R.id.texts, null)
        text(R.id.heading, board.title, p.ink)
        // Launcher hosts can reuse the previous view when updating.
        for (v in listOf(R.id.entries, R.id.ring, R.id.subtitle, R.id.badge, R.id.add_task, R.id.grid, R.id.empty_day)) show(v, false)
        if (kind == Kind.TASKS) {
            show(R.id.add_task)
            setTextColor(R.id.add_task, p.accent)
            setOnClickPendingIntent(R.id.add_task, open(c, "epoch.task"))
        }
        if (board.message != null) {
            if (!small) text(R.id.empty_day, board.message, p.muted)
            else if (kind == Kind.TASKS && board.message == "No tasks today")
                text(R.id.subtitle, "All clear", p.muted)
            else text(R.id.subtitle, board.message, p.muted)
        } else if (kind == Kind.GITHUB) {
            val streak = board.streak(day)
            text(R.id.badge, "$streak d", p.accent)
            setContentDescription(R.id.badge, "$streak day streak")
            show(R.id.grid)
            setImageViewBitmap(R.id.grid, heatmap(board, p, day, small))
            setContentDescription(R.id.grid, if (small) "Activity over seven days" else "Activity over ten weeks")
        } else if (small && kind == Kind.TASKS) {
            val next = board.rows.firstOrNull { !it.done }
            if (next == null) {
                text(R.id.subtitle, "All done", p.accent)
            } else {
                text(R.id.heading, next.name.take(100), p.ink)
                text(R.id.subtitle, (if (narrow) "" else "○  ") + next.detail(c).ifEmpty {
                    if (narrow) "○ Done" else "Mark done"
                }, p.accent)
                setOnClickPendingIntent(R.id.texts, change(c, id, day, next))
                setContentDescription(R.id.texts, "Complete " + next.name + " " + next.detail(c))
            }
        } else if (small) {
            show(R.id.ring)
            setImageViewBitmap(R.id.ring, ring(board, p))
            text(R.id.subtitle, "${board.done}/${board.rows.size}" + (if (narrow) "" else " done"), p.muted)
        } else {
            if (kind != Kind.TASKS) text(R.id.badge, "${board.done}/${board.rows.size}", p.accent)
            show(R.id.entries)
            setPendingIntentTemplate(R.id.entries, change(c, id, day))
            if (Build.VERSION.SDK_INT >= 31) {
                val items = RemoteViews.RemoteCollectionItems.Builder().setViewTypeCount(1)
                board.rows.forEachIndexed { index, row -> items.addItem(index.toLong(), entryView(c, row, p)) }
                setRemoteAdapter(R.id.entries, items.build())
            } else {
                val service = Intent(c, WidgetRows::class.java).setData(Uri.parse("epoch://rows/$id/$day"))
                    .putExtra("day", day).putExtra("kind", kind.name)
                setRemoteAdapter(R.id.entries, service)
            }
        }
    }
    return view
}
