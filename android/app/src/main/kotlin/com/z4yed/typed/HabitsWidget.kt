package com.z4yed.typed

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.graphics.Paint
import android.graphics.RectF
import android.os.Bundle
import android.view.View
import android.widget.RemoteViews
import kotlin.math.ceil

/** Habits as tiles to tap; with room for it, each one's week in blocks. */
class HabitsWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        ids.forEach { updateWidget(context, manager, it) }
        WidgetHelper.scheduleDayRollover(context)
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        manager: AppWidgetManager,
        id: Int,
        newOptions: Bundle,
    ) = updateWidget(context, manager, id)

    companion object {
        private const val PAD = 12f
        private const val GAP = 6f

        /** The week keeps this much on every side. */
        private const val WEEK_PAD = 20f
        private const val WEEK_GAP = 12f

        /** The mark and the space around it, beside the tiles. */
        private const val MARK = 30f

        fun updateWidget(context: Context, manager: AppWidgetManager, id: Int) {
            val (w, h) = WidgetHelper.sizeDp(context, manager, id) ?: (172 to 172)
            val book = HabitStore.load(context)
            val today = WidgetHelper.localEpochDay()
            val views = RemoteViews(context.packageName, R.layout.widget_habits)
            views.removeAllViews(R.id.widget_habits_rows)
            views.setOnClickPendingIntent(R.id.widget_habits_root, WidgetHelper.openAppIntent(context))
            views.setViewVisibility(
                R.id.widget_habits_empty,
                if (book.habits.isEmpty()) View.VISIBLE else View.GONE,
            )
            val asWeek = book.habits.isNotEmpty() && w >= 250 && h >= 150
            views.setViewVisibility(R.id.widget_habits_mark, if (asWeek) View.GONE else View.VISIBLE)
            views.removeAllViews(R.id.widget_habits_week_rows)
            views.setViewVisibility(R.id.widget_habits_week, if (asWeek) View.VISIBLE else View.GONE)
            if (book.habits.isEmpty()) {
                views.setOnClickPendingIntent(R.id.widget_habits_root, WidgetHelper.newHabitIntent(context))
            }
            when {
                book.habits.isEmpty() -> Unit
                asWeek -> week(context, views, book, today, w.toFloat(), h.toFloat())
                else -> tiles(context, views, book, today, w.toFloat(), h.toFloat())
            }
            manager.updateAppWidget(id, views)
        }

        /** In their own order; when they don't all fit, those left to do come first. */
        private fun pick(book: HabitStore.Book, today: Long, room: Int): List<HabitStore.Habit> {
            val fit = book.habits.size <= room
            return book.habits
                .sortedBy { h -> if (fit) 0 else if (h.done(today)) 1 else if (h.due(today)) 0 else 2 }
                .take(room)
        }

        private fun describe(h: HabitStore.Habit, today: Long) = when {
            h.done(today) -> "${h.name}, done"
            h.counted -> "${h.name}, ${h.amount(today)} of ${h.goal} ${h.unit}"
            else -> "${h.name}, not done"
        }

        private fun tiles(
            context: Context,
            views: RemoteViews,
            book: HabitStore.Book,
            today: Long,
            w: Float,
            h: Float,
        ) {
            val room = w - 2 * PAD - MARK
            val cols = ((room + GAP) / 74).toInt().coerceIn(1, 4)
            val most = ((h - 2 * PAD + GAP) / 72).toInt().coerceIn(1, 3)
            val habits = pick(book, today, cols * most)
            val rows = ceil(habits.size / cols.toFloat()).toInt()
            val tw = (room - GAP * (cols - 1)) / cols
            val th = (h - 2 * PAD - GAP * (rows - 1)) / rows
            for (chunk in habits.chunked(cols)) {
                val row = RemoteViews(context.packageName, R.layout.widget_habits_tile_row)
                for (i in 0 until cols) {
                    val habit = chunk.getOrNull(i)
                    val cell = RemoteViews(context.packageName, R.layout.widget_habits_tile)
                    if (habit != null) {
                        WidgetArt.set(cell, R.id.widget_habits_tile, context, tw, th) {
                            tile(habit, today, tw, th)
                        }
                        cell.setContentDescription(R.id.widget_habits_tile, describe(habit, today))
                        cell.setOnClickPendingIntent(
                            R.id.widget_habits_tile,
                            HabitActionReceiver.intent(context, HabitActionReceiver.TAP, habit.id),
                        )
                    }
                    row.addView(R.id.widget_habits_tile_row, cell)
                }
                views.addView(R.id.widget_habits_rows, row)
            }
        }

        private fun WidgetArt.tile(h: HabitStore.Habit, today: Long, w: Float, height: Float) {
            val hue = hue(h.hue)
            val done = h.done(today)
            val r = RectF(0f, 0f, w, height)
            if (done) lit(r, 16f, hue) else block(r, 16f, tile)
            glyph(h, 9f, 9f, 26f, if (done) hue.on else hue.ink)
            if (done) {
                check(w - 27, 10f, 18f, hue.on)
            } else if (h.counted) {
                text("${h.amount(today)}/${h.goal}", w - 10, 24f, 12f, muted, w - 44, align = Paint.Align.RIGHT)
                val bar = RectF(9f, 39f, w - 9, 43f)
                block(bar, 2f, color(R.color.widget_track))
                val share = h.amount(today) / h.goal.toFloat()
                if (share > 0) lit(RectF(9f, 39f, 9 + (w - 18) * share, 43f), 2f, hue)
            }
            text(h.short, 9f, height - 10, 12.5f, if (done) hue.on else fg, w - 14, bold = true, least = 10f)
        }

        private fun week(
            context: Context,
            views: RemoteViews,
            book: HabitStore.Book,
            today: Long,
            w: Float,
            h: Float,
        ) {
            val inner = w - 2 * WEEK_PAD
            // As wide as the longest name, up to a third; the squares get the rest.
            val longest = book.habits.maxOf { WidgetArt.width(context, it.short, 14f) }
            val names = (26 + longest + 8).coerceIn(70f, maxOf(70f, inner * 0.34f))
            val gap = 5f
            val cell = ((inner - names - 6 * gap) / 7).coerceAtMost(36f)
            val left = inner - 7 * cell - 6 * gap
            val head = 19f
            val room = h - 2 * WEEK_PAD - head
            val habits = pick(book, today, (room / (cell + 8)).toInt().coerceAtLeast(1))
            // From the top down. What is left goes to a new habit, or between
            // the rows when it is too little for that.
            val spare = room - habits.size * (cell + WEEK_GAP)
            val asks = spare >= WEEK_GAP + 32
            val air = if (asks) WEEK_GAP else (WEEK_GAP + spare / habits.size).coerceAtLeast(6f)
            views.setViewVisibility(R.id.widget_habits_new, if (asks) View.VISIBLE else View.GONE)
            views.setOnClickPendingIntent(R.id.widget_habits_new, WidgetHelper.newHabitIntent(context))
            val rowH = cell + air
            val start = book.weekStart(today)

            fun add(height: Float, art: WidgetArt.() -> Unit): RemoteViews {
                val row = RemoteViews(context.packageName, R.layout.widget_habits_week_row)
                WidgetArt.set(row, R.id.widget_habits_week_row, context, inner, height, art)
                return row
            }
            views.addView(
                R.id.widget_habits_week_rows,
                add(head) {
                    mark(1f, 1.5f, 16f)
                    for (i in 0 until 7) {
                        val x = left + i * (cell + gap)
                        val now = start + i == today
                        if (now) block(RectF(x, 0f, x + cell, 19f), 9.5f, color(R.color.widget_accent))
                        text(
                            book.letters[i].toString(), x + cell / 2, 14f, 12f,
                            if (now) color(R.color.widget_on_accent) else muted, cell,
                            bold = now, align = Paint.Align.CENTER,
                        )
                    }
                },
            )
            for (habit in habits) {
                val met = habit.weekly && habit.doneInWeek(start) >= habit.perWeek
                val row = add(rowH) {
                    val hue = hue(habit.hue)
                    glyph(habit, 0f, air + (cell - 18) / 2, 18f, hue.ink)
                    text(habit.short, 26f, air + cell / 2 + 5, 14f, fg, left - 32)
                    for (i in 0 until 7) {
                        val day = start + i
                        val x = left + i * (cell + gap)
                        val r = RectF(x, air, x + cell, rowH)
                        when {
                            habit.done(day) -> lit(r, 8f, hue)
                            day > today -> block(r, 8f, color(R.color.widget_later))
                            !habit.due(day) || (habit.weekly && (day < today || met)) ->
                                dot(r.centerX(), r.centerY(), 2f, muted and 0x00FFFFFF or (0x99 shl 24))
                            day == today -> {
                                val share = habit.amount(day) / habit.goal.toFloat()
                                if (share > 0) {
                                    canvas.save()
                                    canvas.clipRect(r.left, r.bottom - r.height() * share, r.right, r.bottom)
                                    lit(r, 8f, hue)
                                    canvas.restore()
                                }
                                outline(r, 8f, 2f, hue.ink)
                            }
                            else -> block(r, 8f, color(R.color.widget_missed))
                        }
                    }
                }
                row.setContentDescription(
                    R.id.widget_habits_week_row,
                    "${describe(habit, today)}, ${habit.doneInWeek(start)} days this week",
                )
                row.setOnClickPendingIntent(
                    R.id.widget_habits_week_row,
                    HabitActionReceiver.intent(context, HabitActionReceiver.TAP, habit.id),
                )
                views.addView(R.id.widget_habits_week_rows, row)
            }
        }
    }
}
