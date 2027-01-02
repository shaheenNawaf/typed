package com.z4yed.typed

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent

class WidgetBootReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        // Date/timezone rollovers must refresh the date-sensitive widgets
        // (streak "wrote today", finance month) even when the app is closed.
        // DATE_CHANGED only arrives on old releases; the midnight alarm
        // (ACTION_DAY_ROLLOVER) covers Android 8+.
        if (intent.action == WidgetHelper.ACTION_DAY_ROLLOVER ||
            intent.action == Intent.ACTION_BOOT_COMPLETED ||
            intent.action == Intent.ACTION_MY_PACKAGE_REPLACED ||
            intent.action == Intent.ACTION_DATE_CHANGED ||
            intent.action == Intent.ACTION_TIME_CHANGED ||
            intent.action == Intent.ACTION_TIMEZONE_CHANGED ||
            intent.action == Intent.ACTION_LOCALE_CHANGED
        ) {
            if (intent.action == Intent.ACTION_BOOT_COMPLETED) HabitReminders.started(context)
            // A new clock or time zone moves every reminder.
            if (intent.action == Intent.ACTION_TIME_CHANGED ||
                intent.action == Intent.ACTION_TIMEZONE_CHANGED
            ) {
                HabitReminders.sync(context, restart = true)
            }
            WidgetHelper.refreshAll(context)
            if (intent.action == Intent.ACTION_BOOT_COMPLETED ||
                intent.action == Intent.ACTION_MY_PACKAGE_REPLACED
            ) {
                HabitReminders.restore(context)
            }
        }
    }
}
