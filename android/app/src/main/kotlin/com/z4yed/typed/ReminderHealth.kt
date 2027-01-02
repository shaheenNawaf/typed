package com.z4yed.typed

import android.app.AlarmManager
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.os.PowerManager
import android.os.SystemClock
import android.provider.Settings
import androidx.core.app.NotificationManagerCompat

/**
 * Whether reminders get through. Some phones put apps to sleep and hold
 * their alarms back; nothing says so, except a reminder that goes off late.
 */
object ReminderHealth {
    private const val MISSED = "missed"
    private const val EXCUSED = "excused"
    private const val BOOT = "boot"

    /** Android itself may be some minutes late; this is not that. */
    private const val LATE = 30 * 60_000L

    private fun prefs(context: Context) =
        context.getSharedPreferences("reminder_health", Context.MODE_PRIVATE)

    /** An alarm set for [at] is only going off now. */
    fun rang(context: Context, at: Long, now: Long) {
        val started = now - SystemClock.elapsedRealtime()
        if (now - at < LATE || started > at || prefs(context).getLong(EXCUSED, 0) == at) return
        missed(context)
    }

    fun missed(context: Context) {
        prefs(context).edit().putBoolean(MISSED, true).apply()
    }

    /**
     * The phone was off or restarting: not its settings' fault. Android 15
     * says "started" to an app that was force-stopped too, without having
     * restarted, and that one is a reminder held back.
     */
    fun started(context: Context, at: Long) {
        val boot = Settings.Global.getInt(context.contentResolver, Settings.Global.BOOT_COUNT, 0)
        if (prefs(context).getInt(BOOT, -1) == boot) return
        prefs(context).edit().putInt(BOOT, boot).putLong(EXCUSED, at).commit()
    }

    fun seen(context: Context) {
        prefs(context).edit().remove(MISSED).apply()
    }

    fun read(context: Context): Map<String, Any> {
        val alarms = context.getSystemService(AlarmManager::class.java)
        val power = context.getSystemService(PowerManager::class.java)
        return mapOf(
            "missed" to prefs(context).getBoolean(MISSED, false),
            "notifications" to NotificationManagerCompat.from(context).areNotificationsEnabled(),
            "exact" to (Build.VERSION.SDK_INT < Build.VERSION_CODES.S || alarms.canScheduleExactAlarms()),
            "battery" to power.isIgnoringBatteryOptimizations(context.packageName),
            "autostart" to autostart().isNotEmpty(),
            "brand" to Build.MANUFACTURER.replaceFirstChar { it.uppercase() },
        )
    }

    /** Opens the phone's settings where [what] is changed. */
    fun open(context: Context, what: String) {
        val app = Uri.fromParts("package", context.packageName, null)
        val details = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, app)
        val wanted = when {
            what == "notifications" && Build.VERSION.SDK_INT >= Build.VERSION_CODES.O ->
                listOf(
                    Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                        .putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName),
                )
            what == "exact" && Build.VERSION.SDK_INT >= Build.VERSION_CODES.S ->
                listOf(Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM, app))
            what == "autostart" -> autostart().map { Intent().setComponent(it) }
            else -> emptyList()
        }
        for (intent in wanted + details) {
            try {
                return context.startActivity(intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
            } catch (_: Exception) {
                // Not on this phone, or not open to other apps: the next one.
            }
        }
    }

    /**
     * The list of apps allowed to start on their own. Android has no such
     * thing, so these brands' pages are undocumented and may move.
     */
    private fun autostart(): List<ComponentName> {
        val brand = "${Build.MANUFACTURER} ${Build.BRAND}".lowercase()
        fun on(vararg names: String) = names.any { it in brand }
        return when {
            on("xiaomi", "redmi", "poco") -> listOf(
                ComponentName(
                    "com.miui.securitycenter",
                    "com.miui.permcenter.autostart.AutoStartManagementActivity",
                ),
            )
            on("oppo", "realme") -> listOf(
                ComponentName(
                    "com.coloros.safecenter",
                    "com.coloros.safecenter.startupapp.StartupAppListActivity",
                ),
                ComponentName(
                    "com.oppo.safe",
                    "com.oppo.safe.permission.startup.StartupAppListActivity",
                ),
            )
            on("vivo", "iqoo") -> listOf(
                ComponentName(
                    "com.vivo.permissionmanager",
                    "com.vivo.permissionmanager.activity.BgStartUpManagerActivity",
                ),
            )
            on("infinix", "tecno", "itel") -> listOf(
                ComponentName(
                    "com.transsion.phonemaster",
                    "com.cyin.himgr.autostart.AutoStartActivity",
                ),
            )
            else -> emptyList()
        }
    }
}
