package com.z4yed.typed

import android.content.Context
import androidx.core.text.util.LocalePreferences
import org.json.JSONArray
import org.json.JSONObject

/**
 * The habits as Typed last handed them over (lib/habits/habit_widget.dart),
 * with taps made out here laid on top. Typed stays the only writer of the
 * habit book: each tap is queued and applied on its next load or resume.
 */
object HabitStore {
    private const val KEY = "flutter.widget_habits_v1"
    private const val TAPS_KEY = "flutter.widget_pending_habits_v1"

    class Habit(private val o: JSONObject) {
        val id: String = o.optString("id")
        val name: String = o.optString("name")
        val short: String = o.optString("short", name)
        val emoji: String = o.optString("emoji")
        val glyph: Int = o.optInt("glyph")
        val hue: String = o.optString("hue")
        val goal: Int = o.optInt("goal", 1)
        val unit: String = o.optString("unit")
        val weekly: Boolean = o.optBoolean("weekly")
        val perWeek: Int = o.optInt("perWeek", 3)
        val title: String = o.optString("title", name)
        val add: String = o.optString("add", "Add one")
        val lower: String = o.optString("lower", name)
        val rests: Boolean = o.optBoolean("rests")
        val ask: String = o.optString("ask", name)
        val cue: String = o.optString("cue")

        /** Its reminder stays on the lock screen until done. */
        val keep: Boolean = o.optBoolean("keep")
        val reminds get() = remindAt.isNotEmpty()
        val counted get() = goal > 1

        /** Minutes into the day, -1 for any time. */
        val time: Int = minutes(o.optString("time"))
        val remindAt: List<Int> = o.optJSONArray("remindAt").strings().map(::minutes).filter { it >= 0 }

        private val created = o.optLong("created")
        private val weekdays = o.optJSONArray("weekdays").let { a ->
            (0 until (a?.length() ?: 0)).map { a!!.optInt(it) }.toSet()
        }
        private val days get() = o.optJSONObject("days") ?: JSONObject()

        private fun raw(day: Long) = days.optInt("$day", 0)
        fun amount(day: Long) = raw(day).coerceAtLeast(0)
        fun done(day: Long) = raw(day) >= goal

        /** Asked of this day: on schedule and not skipped. */
        fun due(day: Long) =
            day >= created && raw(day) >= 0 && (weekly || ((day + 4) % 7).toInt() in weekdays)

        fun doneInWeek(start: Long) = (start until start + 7).count(::done)

        /** Days in a row up to the day before [day]. */
        fun runBefore(day: Long): Int {
            var n = o.optInt("run")
            for (d in o.optLong("asOf") until day) {
                if (done(d)) n++ else if (due(d)) n = 0
            }
            return n
        }

        /** The run once [day] is done, a made-up miss included. */
        fun runIfDone(day: Long): Int =
            o.optJSONObject("ifDone")?.optInt("$day", 0)?.takeIf { it > 0 }
                ?: if (day < o.optLong("asOf")) o.optInt("run") else runBefore(day) + 1

        /** Two due days in a row missed: a resting reminder comes back. */
        fun slipped(day: Long): Boolean {
            val before = (day - 1 downTo day - 14).filter(::due).take(2)
            return before.size == 2 && before.none(::done)
        }

        fun set(day: Long, amount: Int) {
            // Yesterday, after the run was counted: count it in.
            if (day < o.optLong("asOf") && amount >= goal) {
                o.put("run", runIfDone(day))
                o.remove("ifDone")
            }
            o.put("days", days.put("$day", amount))
        }
    }

    class Book(val json: JSONObject, private val firstDay: Int) {
        val habits: List<Habit> = json.optJSONArray("habits").let { a ->
            (0 until (a?.length() ?: 0)).mapNotNull { a!!.optJSONObject(it) }.map(::Habit)
        }

        // Epoch day 0 was a Thursday (4).
        fun weekStart(day: Long) = day - (day + 11 - firstDay) % 7
        val letters get() = "MTWTFSS".let { it.drop(firstDay - 1) + it.take(firstDay - 1) }

        /** Due on [day] and not done. An x-per-week habit is never owed. */
        fun left(day: Long) = habits.filter { !it.weekly && it.due(day) && !it.done(day) }
    }

    private fun prefs(context: Context) =
        context.getSharedPreferences(WidgetHelper.PREFS_NAME, Context.MODE_PRIVATE)

    fun load(context: Context): Book = Book(
        try {
            JSONObject(prefs(context).getString(KEY, null) ?: "{}")
        } catch (_: Exception) {
            JSONObject()
        },
        firstDayOfWeek(),
    )

    /** The phone's own, 1 = Monday to 7 = Sunday. */
    fun firstDayOfWeek() = listOf("mon", "tue", "wed", "thu", "fri", "sat", "sun")
        .indexOf(LocalePreferences.getFirstDayOfWeek()).coerceAtLeast(0) + 1

    /** One tap: another glass, done, or not done after all. */
    fun tap(context: Context, id: String) = change(context, id, WidgetHelper.localEpochDay()) { h, now ->
        when {
            h.counted && now >= h.goal -> h.goal - 1
            h.counted -> now + 1
            now >= 1 -> 0
            else -> 1
        }
    }

    fun finish(context: Context, id: String, day: Long) =
        change(context, id, day) { h, now -> maxOf(now, h.goal) }

    fun addOne(context: Context, id: String, day: Long) =
        change(context, id, day) { _, now -> now + 1 }

    /** Undo: the day as it was. */
    fun put(context: Context, id: String, day: Long, amount: Int) =
        change(context, id, day) { _, _ -> amount }

    @Synchronized
    private fun change(context: Context, id: String, day: Long, next: (Habit, Int) -> Int) {
        val book = load(context)
        val habit = book.habits.firstOrNull { it.id == id } ?: return
        val amount = next(habit, habit.amount(day))
        habit.set(day, amount)
        val taps = try {
            JSONArray(prefs(context).getString(TAPS_KEY, null) ?: "[]")
        } catch (_: Exception) {
            JSONArray()
        }
        taps.put(JSONObject().put("id", id).put("day", day).put("amount", amount))
        // commit, not apply: the process may die right after.
        prefs(context).edit()
            .putString(KEY, book.json.toString())
            .putString(TAPS_KEY, taps.toString())
            .commit()
        WidgetHelper.refreshHabits(context)
    }

    private fun minutes(hhmm: String): Int {
        val p = hhmm.split(":").mapNotNull { it.toIntOrNull() }
        return if (p.size == 2) p[0] * 60 + p[1] else -1
    }

    private fun JSONArray?.strings() = (0 until (this?.length() ?: 0)).map { this!!.optString(it) }
}
