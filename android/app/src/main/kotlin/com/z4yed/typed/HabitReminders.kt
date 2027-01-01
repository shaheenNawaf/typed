package com.z4yed.typed

import android.Manifest
import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat
import org.json.JSONObject
import java.util.Calendar

/**
 * Habit reminders. One alarm is set at a time, for the next moment any habit
 * asks for. What to say, and whether to say anything, is decided when it goes
 * off, so a habit done on a widget since then stays quiet.
 */
object HabitReminders {
    private const val PREFS = "habit_reminders"
    private const val AT = "at"
    private const val LATER = "later"
    private const val CHANNEL = "typed_habits"
    private const val TAG = "habit"
    private const val HOUR = 3_600_000L

    /** Older than this (the phone was off), a reminder is dropped. */
    private const val FRESH = 3 * HOUR

    private fun prefs(context: Context) = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    /**
     * Sets the next alarm from the habits as they are now. One that is past
     * but hasn't gone off yet (Android may hold it back a few minutes) is
     * kept, unless the clock itself changed ([restart]).
     */
    fun sync(context: Context, restart: Boolean = false) {
        val book = HabitStore.load(context)
        val now = System.currentTimeMillis()
        val waiting = prefs(context).getLong(AT, 0)
        val at = if (!restart && waiting in 1..now) waiting else next(context, book, now)
        arm(context, at)
        dismissDone(context, book)
    }

    fun fire(context: Context) {
        val now = System.currentTimeMillis()
        val at = prefs(context).getLong(AT, 0)
        // Early or stale: nothing to show, just set the right one.
        if (at !in 1..now) return sync(context)
        val book = HabitStore.load(context)
        val later = later(context)
        for (h in book.habits) {
            val snoozed = later.optLong(h.id, 0)
            val isLater = snoozed in 1..at
            if (isLater) later.remove(h.id)
            if (now - at > FRESH) continue
            // A reminder put off past midnight is still about its own day.
            val day = if (isLater) dayOf(snoozed - HOUR) else dayOf(at)
            if ((isLater || instants(h, day).contains(at)) && wanted(book, h, day)) {
                show(context, book, h, day)
            }
        }
        prefs(context).edit().putString(LATER, later.toString()).commit()
        arm(context, next(context, book, maxOf(at, now - FRESH)))
    }

    fun inAnHour(context: Context, id: String) {
        val later = later(context).put(id, System.currentTimeMillis() + HOUR)
        prefs(context).edit().putString(LATER, later.toString()).commit()
        dismiss(context, id)
        sync(context)
    }

    /** After a tap on the notification's own button: gone, or brought up to date. */
    fun answered(context: Context, id: String, day: Long) {
        val book = HabitStore.load(context)
        val habit = book.habits.firstOrNull { it.id == id }
        if (habit == null || habit.done(day)) dismiss(context, id) else show(context, book, habit, day)
    }

    private fun wanted(book: HabitStore.Book, h: HabitStore.Habit, day: Long) = when {
        !h.due(day) || h.done(day) -> false
        h.weekly && h.doneInWeek(book.weekStart(day)) >= h.perWeek -> false
        h.rests -> !h.weekly && h.slipped(day)
        else -> true
    }

    private fun next(context: Context, book: HabitStore.Book, after: Long): Long {
        val later = later(context)
        val today = dayOf(after)
        return book.habits.flatMap { h ->
            // A week covers every schedule; the eighth day, today's own time next week.
            (today..today + 7).filter { h.due(it) }.flatMap { instants(h, it) } +
                listOf(later.optLong(h.id, 0))
        }.filter { it > after }.minOrNull() ?: 0
    }

    private fun instants(h: HabitStore.Habit, day: Long) = h.remindAt.map { minutes ->
        Calendar.getInstance().apply {
            add(Calendar.DAY_OF_YEAR, (day - WidgetHelper.localEpochDay()).toInt())
            set(Calendar.HOUR_OF_DAY, minutes / 60)
            set(Calendar.MINUTE, minutes % 60)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }.timeInMillis
    }

    private fun dayOf(ms: Long) =
        WidgetHelper.localEpochDay(Calendar.getInstance().apply { timeInMillis = ms })

    private fun later(context: Context) = try {
        JSONObject(prefs(context).getString(LATER, null) ?: "{}")
    } catch (_: Exception) {
        JSONObject()
    }

    private fun arm(context: Context, at: Long) {
        prefs(context).edit().putLong(AT, at).commit()
        val alarms = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
        val pending = HabitActionReceiver.intent(context, HabitActionReceiver.FIRE)
        if (at == 0L) return alarms.cancel(pending)
        // To the minute where the user allows it (Alarms & reminders);
        // otherwise Android picks a moment close to it.
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S || alarms.canScheduleExactAlarms()) {
            alarms.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pending)
        } else {
            alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, at, pending)
        }
    }

    /** One true line under the plan, or none. */
    private fun line(book: HabitStore.Book, h: HabitStore.Habit, day: Long): String {
        if (h.weekly) {
            val done = h.doneInWeek(book.weekStart(day))
            return when {
                h.perWeek - done == 1 -> "One more this week and you’re there."
                done > 0 -> "$done of ${h.perWeek} this week."
                else -> ""
            }
        }
        if (h.counted && h.amount(day) > 0) {
            return "${h.amount(day)} of ${h.goal} ${h.unit}".trim() + " today."
        }
        val run = h.runBefore(day)
        return when {
            run > 1 -> "$run days in a row so far."
            run == 0 && h.due(day - 1) && h.done(day - 2) ->
                "Yesterday got away. Today’s a good day to pick it up."
            else -> ""
        }
    }

    private fun show(context: Context, book: HabitStore.Book, h: HabitStore.Habit, day: Long) {
        if (Build.VERSION.SDK_INT >= 33 &&
            context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) !=
            PackageManager.PERMISSION_GRANTED
        ) {
            return
        }
        val manager = context.getSystemService(NotificationManager::class.java)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            manager.createNotificationChannel(
                NotificationChannel(CHANNEL, "Habit reminders", NotificationManager.IMPORTANCE_HIGH),
            )
        }
        val line = line(book, h, day)
        val answer = if (h.counted) HabitActionReceiver.ADD else HabitActionReceiver.DONE
        manager.notify(
            TAG,
            h.id.hashCode(),
            NotificationCompat.Builder(context, CHANNEL)
                .setSmallIcon(R.drawable.ic_stat_typed)
                .setColor(ContextCompat.getColor(context, R.color.widget_accent))
                .setContentTitle(h.title)
                .setContentText(line.ifEmpty { null })
                .setContentIntent(openIntent(context, h.id))
                .setAutoCancel(true)
                .setOnlyAlertOnce(true)
                .setCategory(NotificationCompat.CATEGORY_REMINDER)
                .setPriority(NotificationCompat.PRIORITY_HIGH)
                // Habits can be private: a locked screen set to hide
                // sensitive content says only that Typed has something.
                .setVisibility(NotificationCompat.VISIBILITY_PRIVATE)
                .addAction(
                    0,
                    if (h.counted) h.add else "Done",
                    HabitActionReceiver.intent(context, answer, h.id, day),
                )
                .addAction(
                    0,
                    "In an hour",
                    HabitActionReceiver.intent(context, HabitActionReceiver.LATER, h.id, day),
                )
                .build(),
        )
    }

    private fun openIntent(context: Context, id: String) = PendingIntent.getActivity(
        context,
        9,
        Intent(context, MainActivity::class.java)
            .setAction(WidgetHelper.ACTION_HABIT)
            .setData(Uri.fromParts("habit", id, null))
            .putExtra(WidgetHelper.EXTRA_NOTE_ID, id)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP),
        WidgetHelper.PENDING_INTENT_FLAGS,
    )

    private fun dismiss(context: Context, id: String) =
        context.getSystemService(NotificationManager::class.java).cancel(TAG, id.hashCode())

    private fun dismissDone(context: Context, book: HabitStore.Book) {
        val today = WidgetHelper.localEpochDay()
        for (h in book.habits) if (h.done(today)) dismiss(context, h.id)
    }
}

/** Taps on the Habits widget and on a reminder's buttons, and the alarm. */
class HabitActionReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == FIRE) return HabitReminders.fire(context)
        val id = intent.data?.schemeSpecificPart ?: return
        val day = intent.getLongExtra(DAY, WidgetHelper.localEpochDay())
        when (intent.action) {
            TAP -> HabitStore.tap(context, id)
            LATER -> HabitReminders.inAnHour(context, id)
            DONE -> {
                HabitStore.finish(context, id, day)
                HabitReminders.answered(context, id, day)
            }
            ADD -> {
                HabitStore.addOne(context, id, day)
                HabitReminders.answered(context, id, day)
            }
        }
    }

    companion object {
        const val FIRE = "com.z4yed.typed.HABIT_FIRE"
        const val TAP = "com.z4yed.typed.HABIT_TAP"
        const val DONE = "com.z4yed.typed.HABIT_DONE"
        const val ADD = "com.z4yed.typed.HABIT_ADD"
        const val LATER = "com.z4yed.typed.HABIT_LATER"
        private const val DAY = "day"

        /** The habit goes in the data, which keeps each one's intent apart. */
        fun intent(context: Context, action: String, id: String? = null, day: Long? = null): PendingIntent =
            PendingIntent.getBroadcast(
                context,
                0,
                Intent(context, HabitActionReceiver::class.java).setAction(action).apply {
                    if (id != null) data = Uri.fromParts("habit", id, null)
                    if (day != null) putExtra(DAY, day)
                },
                WidgetHelper.PENDING_INTENT_FLAGS,
            )
    }
}
