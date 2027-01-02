package com.z4yed.typed

import android.app.PendingIntent
import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.BitmapShader
import android.graphics.BlurMaskFilter
import android.graphics.Canvas
import android.graphics.LinearGradient
import android.graphics.Matrix
import android.graphics.Paint
import android.graphics.Path
import android.graphics.PorterDuff
import android.graphics.PorterDuffXfermode
import android.graphics.RadialGradient
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.Typeface
import android.os.Build
import android.provider.Settings
import android.text.TextPaint
import android.text.TextUtils
import android.widget.RemoteViews
import androidx.core.app.NotificationCompat
import androidx.core.content.res.ResourcesCompat
import androidx.core.graphics.ColorUtils
import java.util.Random
import kotlin.math.sin

/**
 * A habit's reminder as a sheet of paper with window light on it
 * (docs/VISUAL-IDENTITY.md, section 8). While it waits the light only reaches
 * the edge; done, it crosses the page and a marker line goes through the name.
 *
 * Android gives a notification a picture at most, so the sheet is drawn here,
 * in units of a [W]-wide page, and scaled to whatever width the phone has.
 */
class ReminderArt(private val context: Context, hue: String, name: String, private val sub: String, private val big: Boolean) {
    private class Paper(shade: Long, shade2: Long, light: Long, light2: Long, mark: Long, ink: Long) {
        val shade = shade.toInt()
        val shade2 = shade2.toInt()
        val light = light.toInt()
        val light2 = light2.toInt()
        val mark = mark.toInt()
        val ink = ink.toInt()
    }

    private class Line(val text: String, val x: Float, val baseline: Float, val width: Float)

    private val paper = when (hue) {
        "tomato" -> Paper(0xFFD58069, 0xFFE5A58D, 0xFFFFF3D6, 0xFFFFE2B4, 0xFFF0502B, 0xFF2B1410)
        "sky" -> Paper(0xFF78A9CA, 0xFFA2C8DF, 0xFFFFFAEA, 0xFFDFF0F4, 0xFF1F86D6, 0xFF0B2238)
        "lime" -> Paper(0xFFA9BE5E, 0xFFC7D78C, 0xFFFDFBE4, 0xFFEDF3C6, 0xFF6F9A0E, 0xFF1F2B05)
        "teal" -> Paper(0xFF67A396, 0xFF96C5BA, 0xFFFBFBEC, 0xFFDCF0E8, 0xFF1E7A6C, 0xFF06261F)
        else -> Paper(0xFF9385CC, 0xFFB6AADF, 0xFFFFF4EC, 0xFFF6DDEB, 0xFF5B4BE0, 0xFF1C1440)
    }
    private val height = if (big) H else STRIP
    private val bold = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
        typeface = font(context, R.font.dm_sans_bold, Typeface.DEFAULT_BOLD)
    }

    /** Big letters stand closer together than small ones. */
    private fun size(size: Float) {
        bold.textSize = size
        bold.letterSpacing = if (size > 30f) -0.035f else -0.02f
    }

    private val lines = if (big) page(name) else strip(name)
    private val last = lines.last()

    // The full stop: beside the last line, and the tick's place once done.
    private val dotX = if (big) 240f else (last.x + last.width + 10f).coerceAtMost(W - 14f)
    private val dotY = last.baseline - bold.textSize * (if (big) 0.29f else 0.2f)

    /** The largest size at which the name fits beside the dot, in whole words. */
    private fun page(name: String): List<Line> {
        val max = 200f
        for (size in 50 downTo 14 step 2) {
            size(size.toFloat())
            val lines = wrap(name, max) ?: continue
            if (lines.size > (if (size > 34) 2 else if (size > 22) 3 else 4)) continue
            return stack(lines, size.toFloat())
        }
        size(18f)
        return stack(cut(name, max, 4), 18f)
    }

    private fun stack(lines: List<String>, size: Float): List<Line> {
        val step = size * 0.96f
        // Centred over the small line, by what the eye sees: caps, no tails.
        val top = 61f - (step * (lines.size - 1) + size * 0.7f) / 2
        return lines.mapIndexed { i, s -> Line(s, 16f, top + size * 0.7f + step * i, bold.measureText(s)) }
    }

    /** One line, two small ones if it must. Room is kept for the tick. */
    private fun strip(name: String): List<Line> {
        val max = 226f
        // A single long word rather shrinks than breaks.
        for (size in 26 downTo (if (name.trim().contains(' ')) 18 else 13)) {
            size(size.toFloat())
            val wide = bold.measureText(name)
            if (wide <= max) return listOf(Line(name, 15f, 24f + size * 0.35f, wide))
        }
        size(16f)
        val lines = wrap(name, max)?.takeIf { it.size <= 2 } ?: cut(name, max, 2)
        val first = if (lines.size == 1) 29.6f else 21f
        return lines.mapIndexed { i, s -> Line(s, 15f, first + 18f * i, bold.measureText(s)) }
    }

    /** Whole words on lines of [max], or null when a word is too long. */
    private fun wrap(text: String, max: Float): List<String>? {
        val out = mutableListOf<String>()
        for (word in text.trim().split(Regex("\\s+"))) {
            if (bold.measureText(word) > max) return null
            val joined = if (out.isEmpty()) word else "${out.last()} $word"
            if (out.isNotEmpty() && bold.measureText(joined) <= max) out[out.size - 1] = joined else out += word
        }
        return out
    }

    /** What doesn't fit at any size: broken anywhere, and cut at the end. */
    private fun cut(text: String, max: Float, most: Int): List<String> {
        val out = mutableListOf<String>()
        var rest = text.trim()
        while (rest.isNotEmpty() && out.size < most - 1) {
            val fits = bold.breakText(rest, true, max, null).coerceAtLeast(1)
            val space = rest.lastIndexOf(' ', fits)
            val end = if (fits < rest.length && space > 0) space else fits
            out += rest.take(end).trim()
            rest = rest.drop(end).trim()
        }
        if (rest.isNotEmpty()) out += TextUtils.ellipsize(rest, bold, max, TextUtils.TruncateAt.END).toString()
        return out
    }

    /**
     * The page at [done] of the way, 0 waiting to 1 crossed out. [reach] is how
     * far the light has come by itself: some of the eight glasses.
     */
    fun draw(done: Float, reach: Float, perUnit: Float, config: Bitmap.Config, footer: String = sub): Bitmap {
        val bitmap = Bitmap.createBitmap((W * perUnit).toInt(), (height * perUnit).toInt(), config)
        val c = Canvas(bitmap)
        c.scale(perUnit, perUnit)
        val page = RectF(0f, 0f, W, height)
        val round = if (big) 18f else 14f
        if (config == Bitmap.Config.ARGB_8888) {
            c.drawRoundRect(page, round, round, Paint(Paint.ANTI_ALIAS_FLAG))
            // Everything after stays inside the rounded page.
            c.saveLayer(page, Paint().apply { xfermode = PorterDuffXfermode(PorterDuff.Mode.SRC_IN) })
        }
        shade(c, page, done)
        light(c, page, maxOf(done, reach), perUnit)
        text(c, done, footer)
        marker(c, done)
        dot(c, done)
        // A light phone's card is almost as pale as the paper.
        c.drawRoundRect(
            RectF(page).apply { inset(0.5f, 0.5f) }, round, round,
            Paint(Paint.ANTI_ALIAS_FLAG).apply {
                style = Paint.Style.STROKE
                strokeWidth = 1f
                color = ColorUtils.setAlphaComponent(paper.shade, 90)
            },
        )
        if (config == Bitmap.Config.ARGB_8888) c.restore()
        return bitmap
    }

    private fun shade(c: Canvas, page: RectF, done: Float) {
        fun lift(color: Int) = ColorUtils.blendARGB(color, paper.light, done / 2)
        c.drawRect(page, Paint(Paint.DITHER_FLAG).apply {
            shader = LinearGradient(0f, 0f, W * 0.8f, height, lift(paper.shade), lift(paper.shade2), Shader.TileMode.CLAMP)
        })
        // Film grain: it lives in the shadow, the light stays clean.
        c.drawRect(page, grain(context, R.drawable.reminder_grain).apply {
            alpha = 72
            xfermode = PorterDuffXfermode(PorterDuff.Mode.OVERLAY)
        })
    }

    /** Sun through a window: slanted panes with soft edges, sliding in. */
    private fun light(c: Canvas, page: RectF, t: Float, perUnit: Float) {
        val pane = if (big) 104f else 84f
        val bar = if (big) 11f else 7f
        val lean = if (big) 58f else 20f
        val from = if (big) 192f else (last.x + last.width - 20f).coerceIn(70f, 205f)
        val x0 = from + (-46f - from) * t
        val rows = if (big) listOf(-12f to 92f, 103f to 170f) else listOf(-6f to 60f)
        val panes = Path()
        for (i in 0 until 5) for ((top, bottom) in rows) {
            fun edge(y: Float) = x0 + i * (pane + bar) + lean * (1 - y / height)
            panes.moveTo(edge(top), top)
            panes.lineTo(edge(top) + pane, top)
            panes.lineTo(edge(bottom) + pane, bottom)
            panes.lineTo(edge(bottom), bottom)
            panes.close()
        }
        val soft = BlurMaskFilter((if (big) 4.4f else 2.4f) * perUnit, BlurMaskFilter.Blur.NORMAL)
        c.save()
        c.clipRect(page)
        // A blur counts in pixels: drawn at that size, then put back.
        c.scale(1 / perUnit, 1 / perUnit)
        panes.transform(Matrix().apply { setScale(perUnit, perUnit) })
        c.drawPath(panes, Paint(Paint.ANTI_ALIAS_FLAG or Paint.DITHER_FLAG).apply {
            maskFilter = soft
            shader = RadialGradient(
                W * 0.82f * perUnit, height * 0.36f * perUnit, (150f + 100f * t) * perUnit,
                paper.light, paper.light2, Shader.TileMode.CLAMP,
            )
        })
        c.restore()
        c.drawRect(page, grain(context, R.drawable.reminder_specks).apply { alpha = 30 })
    }

    private fun text(c: Canvas, done: Float, footer: String) {
        bold.color = ColorUtils.setAlphaComponent(paper.ink, (255 * (1 - 0.38f * done)).toInt())
        for (l in lines) c.drawText(l.text, l.x, l.baseline, bold)
        if (!big || footer.isEmpty()) return
        val p = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
            typeface = font(context, R.font.dm_sans_medium, Typeface.DEFAULT)
            textSize = 14f
            color = ColorUtils.setAlphaComponent(paper.ink, 224)
        }
        val wide = p.measureText(footer)
        if (wide > W - 36f) p.textSize = maxOf(11.5f, 14f * (W - 36f) / wide)
        c.drawText(TextUtils.ellipsize(footer, p, W - 36f, TextUtils.TruncateAt.END).toString(), 18f, 134f, p)
    }

    /** A felt-tip line through each line of the name, one after the other. */
    private fun marker(c: Canvas, done: Float) {
        if (done <= 0f) return
        val thick = (bold.textSize * 0.26f).coerceAtLeast(5f)
        lines.forEachIndexed { i, l ->
            val t = (done * lines.size - i).coerceIn(0f, 1f)
            if (t == 0f) return@forEachIndexed
            val x0 = l.x - 5f
            val x1 = (l.x + l.width + 7f).coerceAtMost(if (big) 222f else W - 42f)
            val y = l.baseline - bold.textSize * 0.28f
            // A flat nib: the same wobble every time, so the line only grows.
            val dry = Random(11L + i)
            val a = FloatArray(4) { dry.nextFloat() * 6.3f }
            val upper = mutableListOf<Pair<Float, Float>>()
            val lower = mutableListOf<Pair<Float, Float>>()
            val end = x0 + (x1 - x0) * t
            if (end - x0 < 3f) return@forEachIndexed
            val steps = ((end - x0) / 1.5f).toInt().coerceAtLeast(2)
            for (k in 0..steps) {
                val x = x0 + (end - x0) * k / steps
                val along = (x - x0) / (x1 - x0)
                val bow = y + 2f - 4f * along + 1.6f * sin(along * 7f)
                // Rounded corners, and edges that breathe rather than shake.
                val near = (minOf(x - x0, end - x) / 3f).coerceAtMost(1f)
                val tip = 0.6f + 0.4f * sin(near * 1.57f)
                upper += x to bow - thick / 2 * tip * (1 + 0.07f * sin(x / 9f + a[0]) + 0.04f * sin(x / 2.7f + a[1]))
                lower += x to bow + thick / 2 * tip * (1 + 0.09f * sin(x / 12f + a[2]) + 0.05f * sin(x / 3.3f + a[3]))
            }
            val path = Path().apply {
                moveTo(upper[0].first, upper[0].second)
                upper.drop(1).forEach { lineTo(it.first, it.second) }
                lower.asReversed().forEach { lineTo(it.first, it.second) }
                close()
            }
            c.drawPath(path, Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = ColorUtils.setAlphaComponent(paper.mark, 235)
                // Ink: the word still shows through.
                xfermode = PorterDuffXfermode(PorterDuff.Mode.MULTIPLY)
            })
        }
    }

    private fun dot(c: Canvas, done: Float) {
        val p = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = paper.mark }
        if (done < 1f) {
            c.drawCircle(dotX, dotY, (if (big) 15f else 6f) * (1 + 0.35f * done), p)
            return
        }
        val x = if (big) 244f else W - 24f
        val y = if (big) dotY else 24f
        val r = if (big) 23f else 14f
        c.drawCircle(x, y, r, p)
        val k = r / 17f
        c.drawPath(
            Path().apply {
                moveTo(x - 7 * k, y + 0.5f * k)
                rLineTo(5 * k, 5 * k)
                rLineTo(9.5f * k, -10.5f * k)
            },
            Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = paper.light
                style = Paint.Style.STROKE
                strokeWidth = 3 * k
                strokeCap = Paint.Cap.ROUND
                strokeJoin = Paint.Join.ROUND
            },
        )
    }

    companion object {
        private const val W = 292f
        private const val H = 150f

        /** A closed notification's: the least Android promises. */
        private const val STRIP = 48f
        private const val SHARP = 3f
        private const val MOVING = 1.7f
        private const val FRAMES = 11

        private val fonts = HashMap<Int, Typeface>()

        private fun font(context: Context, id: Int, other: Typeface) = fonts.getOrPut(id) {
            try {
                ResourcesCompat.getFont(context, id)
            } catch (_: Exception) {
                null
            } ?: other
        }

        private val grains = HashMap<Int, Bitmap>()

        private fun grain(context: Context, id: Int): Paint {
            val tile = grains.getOrPut(id) {
                BitmapFactory.decodeResource(context.resources, id, BitmapFactory.Options().apply { inScaled = false })
            }
            return Paint(Paint.FILTER_BITMAP_FLAG).apply {
                shader = BitmapShader(tile, Shader.TileMode.REPEAT, Shader.TileMode.REPEAT).apply {
                    setLocalMatrix(Matrix().apply { setScale(0.5f, 0.5f) })
                }
            }
        }

        /**
         * Puts the waiting page on a notification, closed and open; [tap] is
         * what touching it does. [share] of a counted day lets some light in.
         */
        fun waiting(
            context: Context, n: NotificationCompat.Builder, hue: String, name: String, sub: String,
            share: Float, tap: PendingIntent, tapWords: String,
        ) = dress(n) { big ->
            val art = ReminderArt(context, hue, name, sub, big)
            still(context, art.draw(0f, share * 0.6f, SHARP, Bitmap.Config.ARGB_8888)).apply {
                setOnClickPendingIntent(R.id.reminder_picture, tap)
                setContentDescription(
                    R.id.reminder_picture,
                    listOf(name, sub, tapWords).filter { it.isNotEmpty() }.joinToString(". "),
                )
            }
        }

        /** The same page crossed out; [after] is what it says from then on. */
        fun done(
            context: Context, n: NotificationCompat.Builder, hue: String, name: String, before: String, after: String,
        ) = dress(n) { big -> crossed(context, hue, name, before, after, big) }

        private fun dress(n: NotificationCompat.Builder, page: (Boolean) -> RemoteViews) =
            n.setStyle(NotificationCompat.DecoratedCustomViewStyle())
                .setCustomContentView(page(false))
                .setCustomBigContentView(page(true))

        /** The line is drawn once, then stays. */
        private fun crossed(
            context: Context, hue: String, name: String, before: String, after: String, big: Boolean,
        ): RemoteViews {
            val art = ReminderArt(context, hue, name, before, big)
            if (!moves(context)) return still(context, art.draw(1f, 1f, SHARP, Bitmap.Config.ARGB_8888, after))
            val views = RemoteViews(context.packageName, R.layout.reminder_done)
            views.setImageViewBitmap(R.id.reminder_first, art.draw(0f, 0f, MOVING, Bitmap.Config.RGB_565))
            for (i in 1..FRAMES) {
                val t = i / FRAMES.toFloat()
                val end = i == FRAMES
                views.addView(
                    R.id.reminder_frames,
                    // Smaller while it moves: Android drops a notification's
                    // pictures when they add up to five megabytes.
                    still(
                        context,
                        art.draw(
                            if (end) 1f else 1 - (1 - t) * (1 - t), 0f,
                            if (end) SHARP else MOVING, Bitmap.Config.RGB_565, if (end) after else before,
                        ),
                    ),
                )
            }
            return views
        }

        private fun still(context: Context, picture: Bitmap) =
            RemoteViews(context.packageName, R.layout.reminder_card).apply {
                setImageViewBitmap(R.id.reminder_picture, picture)
            }

        /** Frames are rounded by their parent, which Android can do from 12 on. */
        private fun moves(context: Context) = Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
            Settings.Global.getFloat(context.contentResolver, Settings.Global.ANIMATOR_DURATION_SCALE, 1f) > 0f
    }
}
