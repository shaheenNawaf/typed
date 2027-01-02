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
import android.os.Bundle
import android.service.notification.StatusBarNotification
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
 *
 * A habit set to keep its reminder gets one that stays until it is done, put
 * off or the day is over. Swiped away it returns once, without a sound.
 */
object HabitReminders {
    private const val PREFS = "habit_reminders"
    private const val AT = "at"
    private const val LATER = "later"

    /** Reminders staying until done, and ones that came back: habit to day. */
    private const val KEPT = "kept"
    private const val BACK = "back"

    /** On a notification: its day, and everything it was drawn from. */
    private const val DAY = "day"
    private const val LOOK = "look"
    private const val CHANNEL = "typed_habits"
    private const val CHECKS = "typed_habit_checks"
    private const val TAG = "habit"
    private const val ASK = "ask"
    private const val LEFT = "left"

    /** What the alarm being waited for is, when it is [ASK] or [LEFT]. */
    private const val NUDGE = "nudge"
    private const val NUDGED = "nudged"
    private const val TICKS = "ticks"
    const val HOUR = 3_600_000L

    /** The habit whose own button was just pressed: [answered] speaks for it. */
    private var answering: String? = null

    /** Older than this (the phone was off), a reminder is dropped. */
    private const val FRESH = 3 * HOUR

    private fun prefs(context: Context) = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    /**
     * Sets the next alarm from the habits as they are now. One that is past
     * but hasn't gone off yet (Android may hold it back a few minutes) is
     * kept, unless the clock itself changed ([restart]).
     */
    fun sync(context: Context, restart: Boolean = false) {
        TaskReminders.sync(context)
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
            // A reminder put off past midnight is still about its own day.
            val day = if (isLater) dayOf(snoozed - HOUR) else dayOf(at)
            // One that stays until done is worth showing all day.
            val keeps = h.keep && day == dayOf(now)
            if (now - at > FRESH && !keeps) continue
            val due = isLater || instants(h, day).any { it == at || keeps && it in at..now }
            if (due && wanted(book, h, day)) {
                val returns = isLater && json(context, BACK).optLong(h.id) == day
                show(context, book, h, day, quiet = returns)
            }
        }
        prefs(context).edit().putString(LATER, later.toString()).commit()
        if (now - at <= FRESH && dayOf(now) == dayOf(at)) {
            when (prefs(context).getString(NUDGE, null)) {
                ASK -> ask(context, book, dayOf(at))
                LEFT -> evening(context, book, dayOf(at))
            }
        }
        armNext(context, book, maxOf(at, now - FRESH))
    }

    fun inAnHour(context: Context, id: String) {
        later(context, id)
        mark(context, BACK, id, null)
        dismiss(context, id)
        sync(context)
    }

    private fun later(context: Context, id: String) {
        val later = later(context).put(id, System.currentTimeMillis() + HOUR)
        prefs(context).edit().putString(LATER, later.toString()).commit()
    }

    /**
     * A kept one was swiped away. Once, that may be an accident: it returns in
     * an hour, in silence. Android says the same when its time runs out.
     */
    fun swiped(context: Context, id: String, day: Long) {
        mark(context, KEPT, id, null)
        if (day == WidgetHelper.localEpochDay() && json(context, BACK).optLong(id) != day &&
            dayOf(System.currentTimeMillis() + HOUR) == day
        ) {
            mark(context, BACK, id, day)
            later(context, id)
        }
        sync(context)
    }

    /** A restart or an update of Typed clears what was waiting. */
    fun restore(context: Context) {
        val book = HabitStore.load(context)
        val today = WidgetHelper.localEpochDay()
        for (h in book.habits) {
            if (h.keep && keeping(context, h.id, today) && wanted(book, h, today) &&
                active(context).none { it.tag == TAG && it.id == h.id.hashCode() }
            ) {
                show(context, book, h, today, quiet = true)
            }
        }
        TaskReminders.sync(context, restore = true)
    }

    /** Runs [change], then shows on [id]'s reminder what came of it. */
    fun answer(context: Context, id: String, day: Long, change: () -> Unit) {
        val was = HabitStore.load(context).habits.firstOrNull { it.id == id }?.amount(day) ?: 0
        answering = id
        try {
            change()
        } finally {
            answering = null
        }
        answered(context, id, day, was)
    }

    /** After a tap on the notification's own button: gone, or brought up to date. */
    private fun answered(context: Context, id: String, day: Long, was: Int) {
        val book = HabitStore.load(context)
        val habit = book.habits.firstOrNull { it.id == id }
        when {
            habit == null -> dismiss(context, id)
            habit.done(day) -> praise(context, book, habit, day, was)
            else -> show(context, book, habit, day, quiet = true)
        }
    }

    fun notYesterday(context: Context, id: String) = manager(context).cancel(ASK, id.hashCode())

    /** "Did both": everything the evening message was about. */
    fun finishLeft(context: Context, day: Long) {
        val left = left(context, HabitStore.load(context), day)
        for (h in left) HabitStore.finish(context, h.id, day)
        manager(context).cancel(LEFT, 0)
        val last = left.maxByOrNull { it.runIfDone(day) } ?: return
        praise(context, HabitStore.load(context), last, day, 0, alone = left.size == 1)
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
                    instant(eveningAt(context, book, it), it) to LEFT,
                )
            }.filter { it.first > after }.minByOrNull { it.first }
        }
        val at = listOfNotNull(reminder, nudge?.first).minOrNull() ?: 0
        arm(context, at, nudge?.second.takeIf { nudge?.first == at })
    }

    private fun instants(h: HabitStore.Habit, day: Long) = h.remindAt.map { instant(it, day) }

    fun instant(minutes: Int, day: Long) =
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
    private fun eveningAt(context: Context, book: HabitStore.Book, day: Long): Int {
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

    /** Still open on [day], without the ones whose own reminder is waiting. */
    private fun left(context: Context, book: HabitStore.Book, day: Long) =
        book.left(day).filter { !keeping(context, it.id, day) }

    /** Everything still open, in one message, if a reminder went unanswered. */
    private fun evening(context: Context, book: HabitStore.Book, day: Long) {
        val left = left(context, book, day)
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
     * After Done: the line goes through the name, with what is true now under
     * it, then gone by itself. No sound. [was] is the day's amount before, for
     * Undo. [alone] is false when it stands for several.
     */
    private fun praise(
        context: Context,
        book: HabitStore.Book,
        h: HabitStore.Habit,
        day: Long,
        was: Int,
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
        mark(context, KEPT, h.id, null)
        val n = builder(context, CHANNEL)
            .setContentTitle(if (fact.isEmpty()) "Done" else "Done. $fact")
            .setContentText(if (all) "That’s everything for today." else null)
            .setContentIntent(openIntent(context, h.id))
            .setSilent(true)
            .setTimeoutAfter(PRAISE)
        if (alone) {
            val before = line(book, h, day).trimEnd('.').ifEmpty { h.cue }
            ReminderArt.done(context, n, h.hue, h.name, before, if (all) "That’s everything for today" else fact.ifEmpty { h.cue })
        }
        // The whole page is a button, so a touch in a pocket can be taken back.
        if (alone && day == today) {
            n.addAction(0, "Undo", HabitActionReceiver.intent(context, HabitActionReceiver.UNDO, h.id, day, was))
        }
        post(context, TAG, h.id.hashCode(), n)
    }

    const val PRAISE = 6_000L

    private fun dayOf(ms: Long) =
        WidgetHelper.localEpochDay(Calendar.getInstance().apply { timeInMillis = ms })

    private fun later(context: Context) = json(context, LATER)

    private fun arm(context: Context, at: Long, nudge: String?) {
        prefs(context).edit().putLong(AT, at).putString(NUDGE, nudge).commit()
        setAlarm(context, at, HabitActionReceiver.intent(context, HabitActionReceiver.FIRE))
    }

    /** Sets the one alarm [pending] stands for; 0 for none. */
    fun setAlarm(context: Context, at: Long, pending: PendingIntent) {
        val alarms = context.getSystemService(Context.ALARM_SERVICE) as? AlarmManager ?: return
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
                "Today’s a good day to pick it up."
            else -> ""
        }
    }

    private fun look(book: HabitStore.Book, h: HabitStore.Habit, day: Long) =
        listOf(h.title, h.hue, h.goal, h.amount(day), h.add, h.keep, line(book, h, day)).joinToString("|")

    private fun show(
        context: Context, book: HabitStore.Book, h: HabitStore.Habit, day: Long, quiet: Boolean = false,
    ) {
        val line = line(book, h, day)
        val answer = HabitActionReceiver.intent(
            context, if (h.counted) HabitActionReceiver.ADD else HabitActionReceiver.DONE, h.id, day,
        )
        val words = if (h.counted) h.add else "Done"
        val n = builder(context, CHANNEL)
            .setContentTitle(h.title)
            .setContentText(line.ifEmpty { null })
            .setContentIntent(openIntent(context, h.id))
            .setSilent(quiet)
            .addExtras(Bundle().apply {
                putLong(DAY, day)
                putString(LOOK, look(book, h, day))
            })
            .addAction(0, words, answer)
            .addAction(
                0,
                "In an hour",
                HabitActionReceiver.intent(context, HabitActionReceiver.LATER, h.id, day),
            )
        ReminderArt.waiting(
            context, n, h.hue, h.name, line.trimEnd('.').ifEmpty { h.cue },
            h.amount(day).toFloat() / h.goal, answer, words,
        )
        // Put off past midnight it is yesterday's, and no longer stays.
        val keep = h.keep && day == WidgetHelper.localEpochDay()
        mark(context, KEPT, h.id, day.takeIf { keep })
        if (keep) stay(n, HabitActionReceiver.intent(context, HabitActionReceiver.SWIPED, h.id, day))
        post(context, TAG, h.id.hashCode(), n)
    }

    /** Stays until answered, or the day is over. */
    fun stay(n: NotificationCompat.Builder, swiped: PendingIntent) {
        val midnight = instant(24 * 60, WidgetHelper.localEpochDay())
        n.setOngoing(true)
            .setAutoCancel(false)
            .setDeleteIntent(swiped)
            // A second into the next day, so it isn't taken for a swipe.
            .setTimeoutAfter(midnight + 1000 - System.currentTimeMillis())
    }

    private fun keeping(context: Context, id: String, day: Long) = json(context, KEPT).optLong(id) == day

    private fun mark(context: Context, key: String, id: String, day: Long?) {
        val days = json(context, key)
        if (day == null) days.remove(id) ?: return else days.put(id, day)
        prefs(context).edit().putString(key, days.toString()).commit()
    }

    fun active(context: Context): List<StatusBarNotification> = manager(context).activeNotifications.toList()

    private fun manager(context: Context) =
        context.getSystemService(NotificationManager::class.java)

    fun builder(context: Context, channel: String) =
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

    fun post(context: Context, tag: String, id: Int, notification: NotificationCompat.Builder) {
        val manager = manager(context)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            // Two, so either can be turned off in the phone's settings.
            manager.createNotificationChannel(
                NotificationChannel(CHANNEL, "Habit reminders", NotificationManager.IMPORTANCE_HIGH),
            )
            manager.createNotificationChannel(
                NotificationChannel(CHECKS, "Habit check-ins", NotificationManager.IMPORTANCE_DEFAULT),
            )
            manager.createNotificationChannel(
                NotificationChannel(TaskReminders.CHANNEL, "Task reminders", NotificationManager.IMPORTANCE_HIGH),
            )
        }
        if (!NotificationManagerCompat.from(context).areNotificationsEnabled()) {
            return ReminderHealth.missed(context)
        }
        // Each its own group: bundled by Android, they turn into lines of text.
        manager.notify(tag, id, notification.setGroup("$tag$id").build())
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

    private fun dismiss(context: Context, id: String) {
        mark(context, KEPT, id, null)
        manager(context).cancel(TAG, id.hashCode())
    }

    private fun dismissDone(context: Context, book: HabitStore.Book) {
        val today = WidgetHelper.localEpochDay()
        for (h in book.habits) {
            if (h.done(today) && h.id != answering) dismiss(context, h.id)
            if (h.done(today - 1)) manager(context).cancel(ASK, h.id.hashCode())
        }
        // A reminder on screen follows the habit: a glass added on the widget,
        // a new name, no longer wanted.
        for (n in active(context)) {
            val look = n.notification.extras.getString(LOOK)?.takeIf { n.tag == TAG } ?: continue
            val day = n.notification.extras.getLong(DAY)
            val h = book.habits.firstOrNull { it.id.hashCode() == n.id }
            when {
                h != null && h.id == answering -> Unit
                h == null -> manager(context).cancel(TAG, n.id)
                !h.reminds || !wanted(book, h, day) -> dismiss(context, h.id)
                look != look(book, h, day) -> show(context, book, h, day, quiet = true)
            }
        }
        // The evening message keeps count while it is there.
        val shown = active(context).any { it.tag == LEFT }
        if (!shown) return
        val left = if (prefs(context).getLong(NUDGED, 0) == today) left(context, book, today) else emptyList()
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
            SWIPED -> HabitReminders.swiped(context, id, day)
            DONE, DID -> HabitReminders.answer(context, id, day) { HabitStore.finish(context, id, day) }
            ADD -> HabitReminders.answer(context, id, day) { HabitStore.addOne(context, id, day) }
            UNDO -> HabitReminders.answer(context, id, day) {
                HabitStore.put(context, id, day, intent.getIntExtra(WAS, 0))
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
        const val SWIPED = "com.z4yed.typed.HABIT_SWIPED"
        const val UNDO = "com.z4yed.typed.HABIT_UNDO"
        private const val DAY = "day"
        private const val WAS = "was"

        /** The habit goes in the data, which keeps each one's intent apart. */
        fun intent(
            context: Context, action: String, id: String? = null, day: Long? = null, was: Int = 0,
        ): PendingIntent =
            PendingIntent.getBroadcast(
                context,
                0,
                Intent(context, HabitActionReceiver::class.java).setAction(action).apply {
                    if (id != null) data = Uri.fromParts("habit", id, null)
                    if (day != null) putExtra(DAY, day)
                    putExtra(WAS, was)
                },
                WidgetHelper.PENDING_INTENT_FLAGS,
            )
    }
}
