package com.z4yed.typed

import android.content.Context
import android.content.Intent
import android.graphics.Paint
import android.widget.RemoteViews
import android.widget.RemoteViewsService
import androidx.core.content.ContextCompat
import org.json.JSONArray
import org.json.JSONObject
import android.text.format.DateFormat
import java.util.Calendar
import java.util.Locale

class TodayRemoteViewsService : RemoteViewsService() {
    override fun onGetViewFactory(intent: Intent): RemoteViewsFactory =
        TodayFactory(applicationContext)

    companion object {
        /** Written by Dart (NoteStorage._writeWidgetPayload). */
        const val ITEMS_KEY = "flutter.widget_today_items_v1"
    }
}

/**
 * What there is to do today, in Home's order: overdue, any time (habits
 * first), then by the clock. Dates arrive absolute (local epoch days) and are
 * judged here, against today, so the list stays right after midnight with
 * the app shut.
 */
private class TodayFactory(
    private val context: Context,
) : RemoteViewsService.RemoteViewsFactory {
    private data class Item(
        val id: String,
        val text: String,
        val title: String,
        val done: Boolean,
        val day: Long,
        val hour: Int,
        val minute: Int,
        val part: String,
        val habit: HabitStore.Habit? = null,
    ) {
        val hasTime get() = hour >= 0 || part.isNotEmpty()
        val minutes get() = when {
            hour >= 0 -> hour * 60 + minute
            part == "morning" -> 9 * 60
            part == "afternoon" -> 14 * 60
            part == "evening" -> 18 * 60
            part == "tonight" -> 20 * 60
            else -> 0
        }
    }

    private var items = emptyList<Item>()
    private var today = 0L

    override fun onCreate() = Unit

    override fun onDataSetChanged() {
        val prefs = context.getSharedPreferences(WidgetHelper.PREFS_NAME, Context.MODE_PRIVATE)
        today = WidgetHelper.localEpochDay()
        val json = try {
            JSONArray(prefs.getString(TodayRemoteViewsService.ITEMS_KEY, null) ?: "[]")
        } catch (_: Exception) {
            JSONArray()
        }
        val all = (0 until json.length()).mapNotNull { i ->
            val o = json.optJSONObject(i) ?: return@mapNotNull null
            Item(
                id = o.optString("id"),
                text = o.optString("text"),
                title = o.optString("title", o.optString("text")),
                done = o.optBoolean("done", false),
                day = o.optLong("day", -1L),
                hour = o.optInt("hour", -1),
                minute = o.optInt("minute", 0),
                part = o.optString("part", ""),
            )
        }
        // Tomorrow's tasks ride along and join once their day comes. An
        // x-per-week habit has no set day, so it isn't owed today.
        val habits = HabitStore.load(context).habits
            .filter { !it.weekly && it.due(today) }
            .map { h ->
                Item(
                    id = h.id,
                    text = h.name,
                    title = h.name,
                    done = h.done(today),
                    day = today,
                    hour = if (h.time >= 0) h.time / 60 else -1,
                    minute = if (h.time >= 0) h.time % 60 else 0,
                    part = "",
                    habit = h,
                )
            }
        items = (habits + all.filter { it.day <= today }).sortedWith(
            compareBy<Item>(
                { rank(it) },
                { if (it.day >= 0) it.day else Long.MAX_VALUE },
                { it.minutes },
            ),
        )
    }

    private fun rank(item: Item): Int = when {
        item.day in 0 until today -> 0
        item.day == today && item.hasTime -> 4
        item.habit != null -> 1
        item.day == today -> 2
        else -> 3
    }

    override fun onDestroy() {
        items = emptyList()
    }

    override fun getCount(): Int = items.size

    override fun getViewTypeCount(): Int = 2

    override fun getViewAt(position: Int): RemoteViews =
        items.getOrNull(position)?.let(::row) ?: loadingView

    private fun row(item: Item): RemoteViews {
        val overdue = item.day in 0 until today
        val habit = item.habit
        val whenText = when {
            habit != null && habit.counted -> "${habit.amount(today)} of ${habit.goal}"
            overdue -> dueLabel(item.day)
            item.day == today && item.hour >= 0 -> clock(item.hour, item.minute)
            item.day == today && item.part.isNotEmpty() ->
                item.part.replaceFirstChar { it.uppercase() }
            else -> ""
        }
        return RemoteViews(context.packageName, R.layout.widget_today_item).apply {
            setTextViewText(R.id.today_item_text, item.title)
            setTextViewText(R.id.today_item_when, whenText)
            // Rows are recycled: always set every state both ways.
            setInt(
                R.id.today_item_text,
                "setPaintFlags",
                if (item.done) Paint.STRIKE_THRU_TEXT_FLAG or Paint.ANTI_ALIAS_FLAG
                else Paint.ANTI_ALIAS_FLAG,
            )
            setTextColor(
                R.id.today_item_text,
                ContextCompat.getColor(
                    context,
                    if (item.done) R.color.widget_muted else R.color.widget_fg,
                ),
            )
            setTextColor(
                R.id.today_item_when,
                ContextCompat.getColor(
                    context,
                    if (overdue && !item.done) R.color.widget_warning else R.color.widget_muted,
                ),
            )
            setImageViewResource(
                R.id.today_item_check,
                when {
                    item.done -> R.drawable.ic_check_filled
                    habit != null && habit.counted -> R.drawable.ic_check_add
                    else -> R.drawable.ic_check_empty
                },
            )
            setContentDescription(
                R.id.today_item_check,
                context.getString(
                    if (item.done) R.string.widget_completed else R.string.widget_incomplete,
                ),
            )
            setViewVisibility(
                R.id.today_item_habit,
                if (habit != null) android.view.View.VISIBLE else android.view.View.GONE,
            )
            if (habit != null) {
                WidgetArt.set(this, R.id.today_item_habit, context, 16f, 16f) {
                    glyph(habit, 0f, 0f, 16f, muted)
                }
                setOnClickFillInIntent(
                    R.id.today_item_check,
                    WidgetHelper.habitRowFillInIntent(WidgetHelper.VERB_HABIT_TAP, habit.id),
                )
                setOnClickFillInIntent(
                    R.id.today_item_root,
                    WidgetHelper.habitRowFillInIntent(WidgetHelper.VERB_HABIT_OPEN, habit.id),
                )
                return@apply
            }
            setOnClickFillInIntent(
                R.id.today_item_check,
                WidgetHelper.toggleRowFillInIntent(item.id, item.text, item.done),
            )
            setOnClickFillInIntent(
                R.id.today_item_root,
                WidgetHelper.openRowFillInIntent().putExtra(WidgetHelper.EXTRA_NOTE_ID, item.id),
            )
        }
    }

    private fun clock(hour: Int, minute: Int): String {
        if (DateFormat.is24HourFormat(context)) return "%02d:%02d".format(Locale.ENGLISH, hour, minute)
        val h = if (hour % 12 == 0) 12 else hour % 12
        return "$h:${minute.toString().padStart(2, '0')} ${if (hour < 12) "AM" else "PM"}"
    }

    private fun dueLabel(day: Long): String {
        val ago = today - day
        if (ago == 1L) return "Yesterday"
        val cal = Calendar.getInstance().apply { add(Calendar.DAY_OF_YEAR, -ago.toInt()) }
        return if (ago < 7) {
            cal.getDisplayName(Calendar.DAY_OF_WEEK, Calendar.SHORT, Locale.ENGLISH) ?: ""
        } else {
            "${cal.getDisplayName(Calendar.MONTH, Calendar.SHORT, Locale.ENGLISH)} " +
                "${cal.get(Calendar.DAY_OF_MONTH)}"
        }
    }

    override fun getLoadingView(): RemoteViews =
        RemoteViews(context.packageName, R.layout.widget_today_item)

    override fun getItemId(position: Int): Long {
        val item = items.getOrNull(position) ?: return -1L
        val occurrence = items.subList(0, position)
            .count { it.id == item.id && it.text == item.text }
        return "${item.id}:${item.text}:$occurrence".hashCode().toLong()
    }

    override fun hasStableIds(): Boolean = true

}
