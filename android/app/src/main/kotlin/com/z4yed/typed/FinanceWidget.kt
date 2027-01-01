package com.z4yed.typed

import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.Context
import android.os.Bundle
import android.text.SpannableString
import android.text.style.RelativeSizeSpan
import android.widget.RemoteViews
import org.json.JSONArray
import org.json.JSONObject
import java.text.NumberFormat
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Locale

/**
 * Money: what is left to spend a day until payday, as on Home. Without a
 * budget, this month's net. Keeps its old class name, so one already on a
 * home screen becomes this.
 */
class FinanceWidget : AppWidgetProvider() {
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

    private class Line(
        val amount: String,
        val unit: String,
        val sub: String,
        /** Next to the smallest one's number. */
        val shortSub: String,
        val wideSub: String = sub,
        /** What is left of the budget, or -1 without one. */
        val left: Float = -1f,
        val over: Boolean = false,
    )

    companion object {
        fun updateWidget(context: Context, manager: AppWidgetManager, id: Int) {
            val (wi, hi) = WidgetHelper.sizeDp(context, manager, id) ?: (300 to 80)
            val w = wi.toFloat()
            val h = hi.toFloat()
            val narrow = w < 230
            val tall = !narrow && h >= 170
            val square = narrow && h >= 130
            val line = payday(context) ?: month(context)
            val layout = when {
                tall -> R.layout.widget_money_tall
                square -> R.layout.widget_money_square
                else -> R.layout.widget_money
            }
            val views = RemoteViews(context.packageName, layout).apply {
                setOnClickPendingIntent(R.id.widget_money_root, WidgetHelper.financeIntent(context))
                setOnClickPendingIntent(R.id.widget_money_add, WidgetHelper.expenseIntent(context))
                setTextViewText(
                    R.id.widget_money_amount,
                    SpannableString(line.amount + line.unit).apply {
                        setSpan(RelativeSizeSpan(0.62f), line.amount.length, length, 0)
                    },
                )
                setTextViewText(
                    R.id.widget_money_sub,
                    if (narrow && !square) line.shortSub else if (w >= 400) line.wideSub else line.sub,
                )
                val cw = if (tall) w - 16 else w
                val ch = if (tall) 84f else h
                WidgetArt.set(this, R.id.widget_money_level, context, cw, ch) {
                    level(cw, ch, if (tall) 14f else 20f, line.left, line.over, square)
                }
                if (tall) latest(context, this, ((h - 16 - 84 - 10) / 34).toInt().coerceIn(1, 8))
            }
            manager.updateAppWidget(id, views)
        }

        private fun latest(context: Context, views: RemoteViews, room: Int) {
            views.removeAllViews(R.id.widget_money_list)
            val all = try {
                JSONArray(
                    context.getSharedPreferences(WidgetHelper.PREFS_NAME, Context.MODE_PRIVATE)
                        .getString("flutter.widget_money_latest_v1", null) ?: "[]",
                )
            } catch (_: Exception) {
                JSONArray()
            }
            for (i in 0 until room) {
                val row = RemoteViews(context.packageName, R.layout.widget_money_entry)
                val e = all.optJSONObject(i)
                // Empty rows keep the others at the top.
                if (e == null && i > 0) {
                    views.addView(R.id.widget_money_list, row)
                    continue
                }
                if (e == null) {
                    row.setTextViewText(R.id.money_entry_when, context.getString(R.string.widget_finance_empty))
                } else {
                    val name = e.optString("name")
                    row.setTextViewText(R.id.money_entry_name, name)
                    row.setTextViewText(R.id.money_entry_when, whenLabel(e.optLong("day")))
                    row.setTextViewText(R.id.money_entry_amount, e.optString("text"))
                    WidgetArt.set(row, R.id.money_entry_icon, context, 18f, 18f) {
                        icon(e.optInt("glyph"), 0f, 0f, 18f, hue(hueOf(name)).ink)
                    }
                }
                views.addView(R.id.widget_money_list, row)
            }
        }

        /** A category keeps its colour, whatever else is in the list. */
        private fun hueOf(category: String) = when (category.lowercase(Locale.ENGLISH)) {
            "food" -> "tomato"
            "transport" -> "sky"
            "groceries" -> "violet"
            "bills" -> "teal"
            "health" -> "lime"
            else -> listOf("tomato", "sky", "violet", "teal", "lime")[category.sumOf { it.code } % 5]
        }

        private fun whenLabel(day: Long): String {
            val ago = (WidgetHelper.localEpochDay() - day).toInt()
            if (ago == 0) return "Today"
            if (ago == 1) return "Yesterday"
            val then = Calendar.getInstance().apply { add(Calendar.DAY_OF_YEAR, -ago) }
            return SimpleDateFormat(if (ago < 7) "EEE" else "MMM d", Locale.ENGLISH).format(then.time)
        }

        private fun read(context: Context, key: String) = try {
            JSONObject(
                context.getSharedPreferences(WidgetHelper.PREFS_NAME, Context.MODE_PRIVATE)
                    .getString(key, null) ?: "{}",
            )
        } catch (_: Exception) {
            JSONObject()
        }

        private fun payday(context: Context): Line? {
            val m = read(context, "flutter.widget_today_money_v1")
            val budget = m.optLong("budget", -1)
            val days = m.optLong("next") - WidgetHelper.localEpochDay()
            // A cutoff that ended while the app was closed says nothing now.
            if (budget <= 0 || days <= 0) return null
            fun whole(minor: Long): String {
                var scale = 1L
                repeat(m.optInt("decimals", 2)) { scale *= 10 }
                return m.optString("symbol", "₱") +
                    NumberFormat.getIntegerInstance(Locale.US).format((minor + scale / 2) / scale)
            }
            val spent = m.optLong("spent")
            val left = budget - spent
            val until = if (days == 1L) "1 day to payday" else "$days days to payday"
            val toGo = if (days == 1L) "1 day to go" else "$days days to go"
            return if (left < 0) {
                Line(whole(-left), " over", until, toGo, over = true)
            } else {
                Line(
                    whole(left / days), " / day", until, toGo, "$until · ${whole(left)} left",
                    left / budget.toFloat(),
                )
            }
        }

        private fun month(context: Context): Line {
            val m = read(context, "flutter.widget_finance_v1")
            val now = Calendar.getInstance()
            val month = now.getDisplayName(Calendar.MONTH, Calendar.LONG, Locale.ENGLISH) ?: ""
            val fresh = m.optInt("monthIndex", -1) ==
                now.get(Calendar.YEAR) * 12 + now.get(Calendar.MONTH)
            val net = m.optString("balanceText")
            return if (!fresh || m.optBoolean("empty", true) || net.isEmpty()) {
                val hint = context.getString(R.string.widget_finance_empty)
                Line(month, "", hint, "No entries yet")
            } else {
                Line(net.removeSuffix(".00"), "", "Net in $month", "this month")
            }
        }
    }
}
