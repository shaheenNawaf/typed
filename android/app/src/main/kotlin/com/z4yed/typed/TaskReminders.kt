package com.z4yed.typed

import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.net.Uri
import org.json.JSONArray
import org.json.JSONObject

/**
 * Reminders for tasks with a time. Typed writes which ones there are
 * (lib/utils/notifications.dart) and takes one off the list once its task is
 * ticked or gone; when they go off, and what became of them, is kept here.
 * They look and wait like a habit's ([ReminderArt], [HabitReminders.stay]).
 */
object TaskReminders {
    const val CHANNEL = "typed_task_reminders"
    private const val KEY = "flutter.task_reminders_v1"
    private const val TAG = "task"
    private const val HUE = "violet"

    /** Later than this (the phone was off), one is dropped. */
    private const val FRESH = 12 * HabitReminders.HOUR

    private class Task(o: JSONObject) {
        val id = o.optInt("id")
        val noteId: String = o.optString("noteId")

        /** The whole line, which finds it in its note. */
        val text: String = o.optString("text")
        val name: String = o.optString("name", text)
        val from: String = o.optString("from")
        val at = o.optLong("ms")
    }

    private fun prefs(context: Context) = context.getSharedPreferences("task_reminders", Context.MODE_PRIVATE)

    private fun tasks(context: Context): List<Task> {
        val all = try {
            JSONArray(
                context.getSharedPreferences(WidgetHelper.PREFS_NAME, Context.MODE_PRIVATE).getString(KEY, null) ?: "[]",
            )
        } catch (_: Exception) {
            JSONArray()
        }
        return (0 until all.length()).mapNotNull { all.optJSONObject(it) }.filter { it.has("ms") }.map(::Task)
    }

    /**
     * What became of each: "at" it was set for, "next" time it goes off (0 for
     * never), "day" it has been waiting on screen since, "back" once it was
     * swiped away, "quiet" if it returns from that, "done".
     */
    private fun states(context: Context) = try {
        JSONObject(prefs(context).getString("states", null) ?: "{}")
    } catch (_: Exception) {
        JSONObject()
    }

    private fun save(context: Context, states: JSONObject) {
        prefs(context).edit().putString("states", states.toString()).commit()
    }

    /** Shows what is due, clears what is gone and sets the next alarm. */
    fun sync(context: Context, restore: Boolean = false) {
        val now = System.currentTimeMillis()
        val today = WidgetHelper.localEpochDay()
        val before = states(context)
        val saved = before.toString()
        val states = JSONObject()
        for (t in tasks(context)) {
            val s = before.optJSONObject("${t.id}")?.takeIf { it.optLong("at") == t.at }
                ?: JSONObject().put("at", t.at).put("next", t.at)
            states.put("${t.id}", s)
            val next = s.optLong("next")
            if (next in 1..now) {
                s.put("next", 0)
                if (now - next < FRESH) {
                    show(context, t, quiet = s.optBoolean("quiet"))
                    s.put("day", today)
                }
                s.remove("quiet")
            } else if (restore && s.optLong("day") == today && !s.optBoolean("done")) {
                show(context, t, quiet = true)
            }
        }
        if (states.toString() != saved) save(context, states)
        for (n in HabitReminders.active(context)) {
            if (n.tag == TAG && !states.has("${n.id}")) cancel(context, n.id)
        }
        val at = states.keys().asSequence().map { states.getJSONObject(it).optLong("next") }
            .filter { it > 0 }.minOrNull() ?: 0
        HabitReminders.setAlarm(context, at, TaskActionReceiver.intent(context, TaskActionReceiver.FIRE))
    }

    private fun change(context: Context, id: Int, edit: JSONObject.() -> Unit) {
        val states = states(context)
        states.optJSONObject("$id")?.edit() ?: return
        save(context, states)
    }

    fun inAnHour(context: Context, id: Int) {
        change(context, id) {
            put("next", System.currentTimeMillis() + HabitReminders.HOUR)
            remove("day")
            remove("back")
        }
        cancel(context, id)
        sync(context)
    }

    /** Swiped away, or the day is over: see [HabitReminders.swiped]. */
    fun swiped(context: Context, id: Int) {
        val today = WidgetHelper.localEpochDay()
        val next = System.currentTimeMillis() + HabitReminders.HOUR
        change(context, id) {
            val again = optLong("day") == today && !has("back") && next < HabitReminders.instant(24 * 60, today)
            remove("day")
            if (again) put("next", next).put("back", true).put("quiet", true)
        }
        sync(context)
    }

    /** Done on the reminder itself, or not after all ([done] false). */
    fun answer(context: Context, id: Int, noteId: String, text: String, done: Boolean) {
        WidgetTodoStore.toggle(context, noteId, text, doneAtTap = !done, always = true)
        // Gone from the list: Typed is open and has taken it in already.
        val t = tasks(context).firstOrNull { it.id == id } ?: return cancel(context, id)
        if (!done) {
            change(context, id) { put("day", WidgetHelper.localEpochDay()) }
            return show(context, t, quiet = true)
        }
        val n = builder(context, t)
            .setContentTitle("Done")
            .setContentText(t.name)
            .setSilent(true)
            .setTimeoutAfter(HabitReminders.PRAISE)
            .addAction(0, "Undo", TaskActionReceiver.intent(context, TaskActionReceiver.UNDO, t.id, t.noteId, t.text))
        ReminderArt.done(context, n, HUE, t.name, t.from, t.from)
        HabitReminders.post(context, TAG, t.id, n)
    }

    /** Ticked or unticked outside the app, on a widget or here. */
    fun ticked(context: Context, noteId: String, text: String, done: Boolean) {
        for (t in tasks(context)) {
            if (t.noteId != noteId || t.text != text) continue
            change(context, t.id) {
                put("done", done)
                if (done) put("next", 0) else if (t.at > System.currentTimeMillis()) put("next", t.at)
            }
            if (done) cancel(context, t.id)
        }
        sync(context)
    }

    private fun builder(context: Context, t: Task) =
        HabitReminders.builder(context, CHANNEL).setContentIntent(
            PendingIntent.getActivity(
                context,
                10,
                Intent(context, MainActivity::class.java)
                    .setAction(WidgetHelper.ACTION_WIDGET_DISPATCH)
                    .setData(Uri.fromParts("task", "${t.id}", null))
                    .putExtra(WidgetHelper.EXTRA_VERB, WidgetHelper.VERB_OPEN)
                    .putExtra(WidgetHelper.EXTRA_NOTE_ID, t.noteId)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP),
                WidgetHelper.PENDING_INTENT_FLAGS,
            ),
        )

    private fun show(context: Context, t: Task, quiet: Boolean) {
        val done = TaskActionReceiver.intent(context, TaskActionReceiver.DONE, t.id, t.noteId, t.text)
        val n = builder(context, t)
            .setContentTitle(t.name)
            .setContentText(t.from.ifEmpty { null })
            .setSilent(quiet)
            .addAction(0, "Done", done)
            .addAction(0, "In an hour", TaskActionReceiver.intent(context, TaskActionReceiver.LATER, t.id))
        ReminderArt.waiting(context, n, HUE, t.name, t.from, 0f, done, "Done")
        HabitReminders.stay(n, TaskActionReceiver.intent(context, TaskActionReceiver.SWIPED, t.id))
        HabitReminders.post(context, TAG, t.id, n)
    }

    private fun cancel(context: Context, id: Int) =
        context.getSystemService(NotificationManager::class.java).cancel(TAG, id)
}

/** The buttons of a task's reminder, and its alarm. */
class TaskActionReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        if (intent.action == FIRE) return TaskReminders.sync(context)
        val id = intent.data?.schemeSpecificPart?.toIntOrNull() ?: return
        when (intent.action) {
            LATER -> TaskReminders.inAnHour(context, id)
            SWIPED -> TaskReminders.swiped(context, id)
            DONE, UNDO -> TaskReminders.answer(
                context, id,
                intent.getStringExtra(WidgetHelper.EXTRA_NOTE_ID) ?: return,
                intent.getStringExtra(WidgetHelper.EXTRA_TODO_TEXT) ?: return,
                done = intent.action == DONE,
            )
        }
    }

    companion object {
        const val FIRE = "com.z4yed.typed.TASK_FIRE"
        const val DONE = "com.z4yed.typed.TASK_DONE"
        const val LATER = "com.z4yed.typed.TASK_LATER"
        const val SWIPED = "com.z4yed.typed.TASK_SWIPED"
        const val UNDO = "com.z4yed.typed.TASK_UNDO"

        fun intent(
            context: Context, action: String, id: Int? = null, noteId: String? = null, text: String? = null,
        ): PendingIntent = PendingIntent.getBroadcast(
            context,
            0,
            Intent(context, TaskActionReceiver::class.java).setAction(action).apply {
                if (id != null) data = Uri.fromParts("task", "$id", null)
                putExtra(WidgetHelper.EXTRA_NOTE_ID, noteId)
                putExtra(WidgetHelper.EXTRA_TODO_TEXT, text)
            },
            WidgetHelper.PENDING_INTENT_FLAGS,
        )
    }
}
