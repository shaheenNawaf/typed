package com.z4yed.typed

import android.app.AlarmManager
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import androidx.core.content.ContextCompat
import org.json.JSONObject
import java.util.Calendar

/**
 * Habit reminders. One alarm is set at a time, for the next moment any habit
 * asks for. What to say, and whether to say anything, is decided when it goes
 * off, so a habit done on a widget since then stays quiet.
 *
 * Two more come on their own for people who use reminders, at most one of
 * them a day: a question the morning after a miss ([ask]), and what is still
 * open in the evening ([left]). Their times follow the hours habits are
 * usually ticked at ([usual]).
 */
object HabitReminders {
    private const val PREFS = "habit_reminders"
    private const val AT = "at"
    private const val LATER = "later"
    private const val CHANNEL = "typed_habits"
    private const val CHECKS = "typed_habit_checks"
    private const val TAG = "habit"
    private const val ASK = "ask"
    private const val LEFT = "left"

    /** What the alarm being waited for is, when it is [ASK] or [LEFT]. */
    private const val NUDGE = "nudge"
    private const val NUDGED = "nudged"
    private const val TICKS = "ticks"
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
        noteTick(context, book)
        val waiting = prefs(context).getLong(AT, 0)
        if (!restart && waiting in 1..now) {
            ReminderHealth.rang(context, waiting, now)
            arm(context, waiting, prefs(context).getString(NUDGE, null))
        } else {
            armNext(context, book, now)
        }
        dismissDone(context, book)
    }

    /** The phone has just started; what it slept through is not its fault. */
    fun started(context: Context) = ReminderHealth.started(context, prefs(context).getLong(AT, 0))

    fun fire(context: Context) {
        val now = System.currentTimeMillis()
        val at = prefs(context).getLong(AT, 0)
        // Early or stale: nothing to show, just set the right one.
        if (at !in 1..now) return sync(context)
        ReminderHealth.rang(context, at, now)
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
        if (now - at <= FRESH && dayOf(now) == dayOf(at)) {
            when (prefs(context).getString(NUDGE, null)) {
                ASK -> ask(context, book, dayOf(at))
                LEFT -> left(context, book, dayOf(at))
            }
        }
        armNext(context, book, maxOf(at, now - FRESH))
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
        when {
            habit == null -> dismiss(context, id)
            habit.done(day) -> praise(context, book, habit, day)
            else -> show(context, book, habit, day)
        }
    }

    fun notYesterday(context: Context, id: String) = manager(context).cancel(ASK, id.hashCode())

    /** "Did both": everything the evening message was about. */
    fun finishLeft(context: Context, day: Long) {
        val left = HabitStore.load(context).left(day)
        for (h in left) HabitStore.finish(context, h.id, day)
        manager(context).cancel(LEFT, 0)
        val last = left.maxByOrNull { it.runIfDone(day) } ?: return
        praise(context, HabitStore.load(context), last, day, alone = left.size == 1)
    }

    private fun wanted(book: HabitStore.Book, h: HabitStore.Habit, day: Long) = when {
        !h.due(day) || h.done(day) -> false
        h.weekly && h.doneInWeek(book.weekStart(day)) >= h.perWeek -> false
        h.rests -> !h.weekly && h.slipped(day)
        else -> true
    }

    private fun armNext(context: Context, book: HabitStore.Book, after: Long) {
        val later = later(context)
        val today = dayOf(after)
        val reminder = book.habits.flatMap { h ->
            // A week covers every schedule; the eighth day, today's own time next week.
            (today..today + 7).filter { h.due(it) }.flatMap { instants(h, it) } +
                listOf(later.optLong(h.id, 0))
        }.filter { it > after }.minOrNull()
        val nudge = if (book.habits.none { it.reminds }) null else {
            (today..today + 1).flatMap {
                listOf(
                    instant(usual(context, it, first = true), it) to ASK,
                    instant(evening(context, book, it), it) to LEFT,
                )
            }.filter { it.first > after }.minByOrNull { it.first }
        }
        val at = listOfNotNull(reminder, nudge?.first).minOrNull() ?: 0
        arm(context, at, nudge?.second.takeIf { nudge?.first == at })
    }

    private fun instants(h: HabitStore.Habit, day: Long) = h.remindAt.map { instant(it, day) }

    private fun instant(minutes: Int, day: Long) =
        Calendar.getInstance().apply {
            add(Calendar.DAY_OF_YEAR, (day - WidgetHelper.localEpochDay()).toInt())
            set(Calendar.HOUR_OF_DAY, minutes / 60)
            set(Calendar.MINUTE, minutes % 60)
            set(Calendar.SECOND, 0)
            set(Calendar.MILLISECOND, 0)
        }.timeInMillis

    private fun minuteNow() = Calendar.getInstance().let {
        it.get(Calendar.HOUR_OF_DAY) * 60 + it.get(Calendar.MINUTE)
    }

    private fun json(context: Context, key: String) = try {
        JSONObject(prefs(context).getString(key, null) ?: "{}")
    } catch (_: Exception) {
        JSONObject()
    }

    /**
     * Remembers when the day's first and last ticks were made, wherever they
     * were made: every one ends in a [sync]. Two weeks are kept, here only.
     */
    private fun noteTick(context: Context, book: HabitStore.Book) {
        val today = WidgetHelper.localEpochDay()
        val done = book.habits.sumOf { it.amount(today) }
        val ticks = json(context, TICKS)
        val day = ticks.optJSONObject("$today") ?: JSONObject()
        val before = day.optInt("done")
        if (done == before) return
        if (done > before) {
            val now = minuteNow()
            if (!day.has("first")) day.put("first", now)
            day.put("last", now)
        }
        ticks.put("$today", day.put("done", done))
        ticks.keys().asSequence().toList()
            .filter { (it.toLongOrNull() ?: 0) < today - 14 }.forEach(ticks::remove)
        prefs(context).edit().putString(TICKS, ticks.toString()).commit()
    }

    /**
     * The minute of the day of the [first] tick, or the last: the middle one
     * of the days before [day], once there are five to go by.
     */
    private fun usual(context: Context, day: Long, first: Boolean): Int {
        val ticks = json(context, TICKS)
        val times = (day - 14 until day)
            .mapNotNull { ticks.optJSONObject("$it") }
            .map { it.optInt(if (first) "first" else "last", -1) }
            .filter { it >= 0 }.sorted()
        val middle = times.getOrNull(times.size / 2).takeIf { times.size >= 5 }
        return if (first) (middle ?: (9 * 60)).coerceIn(7 * 60, 12 * 60)
        else (middle?.plus(30) ?: (20 * 60 + 30)).coerceIn(17 * 60, LATEST)
    }

    /** Half an hour past the usual last tick, and an hour past any reminder. */
    private fun evening(context: Context, book: HabitStore.Book, day: Long): Int {
        val reminded = book.habits.filter { it.due(day) }.flatMap { it.remindAt }.maxOrNull() ?: 0
        return maxOf(usual(context, day, first = false), reminded + 60).coerceAtMost(LATEST)
    }

    private const val LATEST = 22 * 60 + 30

    /** One missed day in a run, the longest one: it may only be unmarked. */
    private fun ask(context: Context, book: HabitStore.Book, day: Long) {
        val missed = day - 1
        val h = book.habits
            .filter {
                it.reminds && !it.rests && !it.weekly && it.due(missed) && it.amount(missed) == 0
            }
            .filter { it.runIfDone(missed) > 1 }
            .maxByOrNull { it.runIfDone(missed) } ?: return
        if (!nudge(context, day)) return
        val today = if (h.due(day)) "today’s" else "the next one’s"
        post(
            context, ASK, h.id.hashCode(),
            builder(context, CHECKS)
                .setContentTitle(h.ask)
                .setContentText("Mark it if you did. If not, $today a good day for it.")
                .setContentIntent(openIntent(context, h.id))
                .addAction(0, "I did", HabitActionReceiver.intent(context, HabitActionReceiver.DID, h.id, missed))
                .addAction(0, "Not yesterday", HabitActionReceiver.intent(context, HabitActionReceiver.DIDNT, h.id)),
        )
    }

    /** Everything still open, in one message, if a reminder went unanswered. */
    private fun left(context: Context, book: HabitStore.Book, day: Long) {
        val left = book.left(day)
        val later = later(context)
        val asked = left.any { h ->
            h.reminds && (!h.rests || h.slipped(day)) && !later.has(h.id) &&
                h.remindAt.max() + 30 <= minuteNow()
        }
        if (!asked || !nudge(context, day)) return
        for (h in left) dismiss(context, h.id)
        showLeft(context, left, day)
    }

    private fun showLeft(context: Context, left: List<HabitStore.Habit>, day: Long, quiet: Boolean = false) {
        val n = left.size
        val count = listOf("One", "Two", "Three", "Four", "Five", "Six").getOrElse(n - 1) { "$n" }
        val names = left.mapIndexed { i, h -> if (i == 0) h.name else h.lower }
        val list = if (n == 1) names[0] else names.dropLast(1).joinToString(", ") + " and " + names.last()
        post(
            context, LEFT, 0,
            builder(context, CHECKS)
                .setContentTitle("$count left for today")
                .setContentText("$list.")
                .setStyle(NotificationCompat.BigTextStyle().bigText("$list."))
                .setContentIntent(WidgetHelper.openAppIntent(context))
                .setSilent(quiet)
                .addAction(
                    0,
                    if (n == 1) "Done" else if (n == 2) "Did both" else "Did them all",
                    HabitActionReceiver.intent(context, HabitActionReceiver.ALL, LEFT, day),
                )
                .addAction(0, "Open", WidgetHelper.openAppIntent(context)),
        )
    }

    /** True the first time it is asked on [day]. */
    private fun nudge(context: Context, day: Long): Boolean {
        if (prefs(context).getLong(NUDGED, 0) == day) return false
        prefs(context).edit().putLong(NUDGED, day).commit()
        return true
    }

    /**
     * After Done: what is true now, then gone by itself. No sound. [alone] is
     * false when it stands for several.
     */
    private fun praise(
        context: Context,
        book: HabitStore.Book,
        h: HabitStore.Habit,
        day: Long,
        alone: Boolean = true,
    ) {
        val today = WidgetHelper.localEpochDay()
        val run = h.runIfDone(day)
        val fact = when {
            !alone -> "That’s everything for today"
            h.weekly -> h.doneInWeek(book.weekStart(day)).let {
                if (it == h.perWeek) "That’s all $it this week" else "$it this week"
            }
            run > 1 -> "$run days in a row"
            else -> ""
        }
        val all = alone && day == today && book.habits.count { it.due(day) && !it.weekly } > 1 &&
            book.left(day).isEmpty()
        post(
            context, TAG, h.id.hashCode(),
            builder(context, CHANNEL)
                .setContentTitle(if (fact.isEmpty()) "Done" else "Done. $fact")
                .setContentText(if (all) "That’s everything for today." else null)
                .setContentIntent(openIntent(context, h.id))
                .setSilent(true)
                .setTimeoutAfter(PRAISE),
        )
    }

    private const val PRAISE = 6_000L

    private fun dayOf(ms: Long) =
        WidgetHelper.localEpochDay(Calendar.getInstance().apply { timeInMillis = ms })

    private fun later(context: Context) = json(context, LATER)

    private fun arm(context: Context, at: Long, nudge: String?) {
        prefs(context).edit().putLong(AT, at).putString(NUDGE, nudge).commit()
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
        val line = line(book, h, day)
        val answer = if (h.counted) HabitActionReceiver.ADD else HabitActionReceiver.DONE
        post(
            context, TAG, h.id.hashCode(),
            builder(context, CHANNEL)
                .setContentTitle(h.title)
                .setContentText(line.ifEmpty { null })
                .setContentIntent(openIntent(context, h.id))
                .addAction(
                    0,
                    if (h.counted) h.add else "Done",
                    HabitActionReceiver.intent(context, answer, h.id, day),
                )
                .addAction(
                    0,
                    "In an hour",
                    HabitActionReceiver.intent(context, HabitActionReceiver.LATER, h.id, day),
                ),
        )
    }

    private fun manager(context: Context) =
        context.getSystemService(NotificationManager::class.java)

    private fun builder(context: Context, channel: String) =
        NotificationCompat.Builder(context, channel)
            .setSmallIcon(R.drawable.ic_stat_typed)
            .setColor(ContextCompat.getColor(context, R.color.widget_accent))
            .setAutoCancel(true)
            .setOnlyAlertOnce(true)
            .setCategory(NotificationCompat.CATEGORY_REMINDER)
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            // Habits can be private: a locked screen set to hide sensitive
            // content says only that Typed has something.
            .setVisibility(NotificationCompat.VISIBILITY_PRIVATE)

    private fun post(context: Context, tag: String, id: Int, notification: NotificationCompat.Builder) {
        val manager = manager(context)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            // Two, so either can be turned off in the phone's settings.
            manager.createNotificationChannel(
                NotificationChannel(CHANNEL, "Habit reminders", NotificationManager.IMPORTANCE_HIGH),
            )
            manager.createNotificationChannel(
                NotificationChannel(CHECKS, "Habit check-ins", NotificationManager.IMPORTANCE_DEFAULT),
            )
        }
        if (!NotificationManagerCompat.from(context).areNotificationsEnabled()) {
            return ReminderHealth.missed(context)
        }
        manager.notify(tag, id, notification.build())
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

    private fun dismiss(context: Context, id: String) = manager(context).cancel(TAG, id.hashCode())

    private fun dismissDone(context: Context, book: HabitStore.Book) {
        val today = WidgetHelper.localEpochDay()
        for (h in book.habits) {
            if (h.done(today)) dismiss(context, h.id)
            if (h.done(today - 1)) manager(context).cancel(ASK, h.id.hashCode())
        }
        // The evening message keeps count while it is there.
        val shown = manager(context).activeNotifications.any { it.tag == LEFT }
        if (!shown) return
        val left = if (prefs(context).getLong(NUDGED, 0) == today) book.left(today) else emptyList()
        if (left.isEmpty()) manager(context).cancel(LEFT, 0) else showLeft(context, left, today, quiet = true)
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
            DIDNT -> HabitReminders.notYesterday(context, id)
            ALL -> HabitReminders.finishLeft(context, day)
            DONE, DID -> {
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
        const val DID = "com.z4yed.typed.HABIT_DID"
        const val DIDNT = "com.z4yed.typed.HABIT_DIDNT"
        const val ALL = "com.z4yed.typed.HABIT_ALL"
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
