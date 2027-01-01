package com.z4yed.typed

import android.content.Context
import android.content.res.Configuration
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.Typeface
import android.graphics.drawable.Icon
import android.os.Build
import android.text.TextPaint
import android.text.TextUtils
import android.widget.RemoteViews
import androidx.core.content.ContextCompat

/**
 * What widget layouts can't do themselves: lit blocks, rings and habit icons,
 * drawn in dp in the app's own colours (docs/VISUAL-IDENTITY.md, section 4).
 */
class WidgetArt private constructor(private val context: Context, val dark: Boolean, val canvas: Canvas) {
    class Hue(val light: Int, val base: Int, val ink: Int, val on: Int)

    fun color(id: Int) = ContextCompat.getColor(context, id)

    val fg get() = color(R.color.widget_fg)
    val muted get() = color(R.color.widget_muted)
    val tile get() = color(R.color.widget_tile)

    /** lib/habits/habit_hue.dart, and what reads on top of each. */
    fun hue(name: String): Hue {
        fun h(a: Long, b: Long, ink: Long, on: Long) = Hue(a.toInt(), b.toInt(), ink.toInt(), on.toInt())
        return when (name) {
            "tomato" -> if (dark) h(0xFFFF8F6E, 0xFFF4623E, 0xFFF8744F, 0xFF2A0E06)
            else h(0xFFFF8A68, 0xFFE4532F, 0xFFE2502C, 0xFF2A0E06)
            "sky" -> if (dark) h(0xFFA9E4FF, 0xFF56B4F5, 0xFF6CC0F7, 0xFF06243A)
            else h(0xFF74C6FA, 0xFF2E93DC, 0xFF2487CF, 0xFF06243A)
            "lime" -> if (dark) h(0xFFE2F7A4, 0xFFB4DC5A, 0xFFBCE06A, 0xFF1F2B05)
            else h(0xFFC2E45C, 0xFF8FBF22, 0xFF6F9A0E, 0xFF1F2B05)
            "teal" -> if (dark) h(0xFF6FC7B4, 0xFF2C8F7F, 0xFF45A896, 0xFF04211B)
            else h(0xFF4FB3A0, 0xFF1E7A6C, 0xFF1E7A6C, 0xFFFFFFFF)
            else -> if (dark) h(0xFFB79CFF, 0xFF6C5CF2, 0xFF9485F8, 0xFFFFFFFF)
            else h(0xFF9C86FF, 0xFF5B4BE0, 0xFF5F4FE6, 0xFFFFFFFF)
        }
    }

    private val paint = Paint(Paint.ANTI_ALIAS_FLAG)

    fun block(r: RectF, radius: Float, color: Int) {
        paint.shader = null
        paint.style = Paint.Style.FILL
        paint.color = color
        canvas.drawRoundRect(r, radius, radius, paint)
    }

    /** Light from the top, leaning 20 degrees, whatever the shape. */
    fun lit(r: RectF, radius: Float, hue: Hue) {
        val dx = 0.342f
        val dy = 0.94f
        val half = (r.width() * dx + r.height() * dy) / 2
        paint.style = Paint.Style.FILL
        paint.color = Color.WHITE
        paint.shader = LinearGradient(
            r.centerX() - dx * half, r.centerY() - dy * half,
            r.centerX() + dx * half, r.centerY() + dy * half,
            intArrayOf(hue.light, hue.base), floatArrayOf(0f, 0.78f), Shader.TileMode.CLAMP,
        )
        canvas.drawRoundRect(r, radius, radius, paint)
        paint.shader = null
    }

    fun outline(r: RectF, radius: Float, width: Float, color: Int) {
        stroke(width, color)
        val in2 = RectF(r).apply { inset(width / 2, width / 2) }
        canvas.drawRoundRect(in2, radius - width / 2, radius - width / 2, paint)
    }

    fun dot(x: Float, y: Float, radius: Float, color: Int) {
        paint.style = Paint.Style.FILL
        paint.color = color
        canvas.drawCircle(x, y, radius, paint)
    }

    /**
     * A budget as a card: bright for the share that is left, from the left or
     * from the bottom up. Over budget, all of it turns red.
     */
    fun level(w: Float, h: Float, radius: Float, left: Float, over: Boolean, up: Boolean) {
        val card = RectF(0f, 0f, w, h)
        block(card, radius, 0xFF0F4038.toInt())
        val share = if (over) 1f else left
        if (share <= 0.02f) return
        canvas.save()
        canvas.clipPath(android.graphics.Path().apply { addRoundRect(card, radius, radius, android.graphics.Path.Direction.CW) })
        // The edge is round on its own side only.
        val full = share >= 0.99f
        val r = when {
            full -> card
            up -> RectF(0f, h * (1 - share), w, h + radius)
            else -> RectF(-radius, 0f, w * share, h)
        }
        lit(r, if (full) 0f else radius, if (over) SPENT else LEFT)
        canvas.restore()
    }

    fun check(x: Float, y: Float, size: Float, color: Int) {
        stroke(size / 8, color)
        canvas.drawPath(
            android.graphics.Path().apply {
                moveTo(x + size * .18f, y + size * .54f)
                lineTo(x + size * .41f, y + size * .76f)
                lineTo(x + size * .84f, y + size * .27f)
            },
            paint,
        )
    }

    private fun stroke(width: Float, color: Int) {
        paint.style = Paint.Style.STROKE
        paint.strokeWidth = width
        paint.strokeCap = Paint.Cap.ROUND
        paint.strokeJoin = Paint.Join.ROUND
        paint.color = color
    }

    /** The user's text size, as far as the space allows. */
    private val scale = context.resources.configuration.fontScale.coerceIn(0.85f, 1.2f)

    fun text(
        s: String,
        x: Float,
        baseline: Float,
        size: Float,
        color: Int,
        max: Float,
        bold: Boolean = false,
        align: Paint.Align = Paint.Align.LEFT,
        /** May shrink to this before it is cut. */
        least: Float = size,
    ) {
        val p = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
            textSize = size * scale
            typeface = Typeface.create(if (bold) "sans-serif-medium" else "sans-serif", Typeface.NORMAL)
            textAlign = align
            this.color = color
        }
        val wide = p.measureText(s)
        if (wide > max) p.textSize = maxOf(least * scale, p.textSize * max / wide * 0.98f)
        canvas.drawText(TextUtils.ellipsize(s, p, max, TextUtils.TruncateAt.END).toString(), x, baseline, p)
    }

    /** The app's "t." in a square of [size]. */
    fun mark(x: Float, y: Float, size: Float) {
        val art = ContextCompat.getDrawable(context, R.drawable.ic_typed) ?: return
        canvas.save()
        canvas.translate(x, y)
        canvas.scale(size / 100, size / 100)
        art.setBounds(0, 0, 100, 100)
        art.draw(canvas)
        canvas.restore()
    }

    /** The habit's icon in a square of [size]. */
    fun glyph(h: HabitStore.Habit, x: Float, y: Float, size: Float, color: Int) {
        if (h.emoji.isEmpty()) return icon(h.glyph, x, y, size, color)
        val p = TextPaint(Paint.ANTI_ALIAS_FLAG).apply { textSize = size * 0.82f }
        canvas.drawText(h.emoji, x, y + size * 0.82f, p)
    }

    /** One of the app's own icons. */
    fun icon(code: Int, x: Float, y: Float, size: Float, color: Int) {
        val p = TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
            this.color = color
            typeface = icons(context) ?: return
            textSize = size
        }
        canvas.drawText(String(Character.toChars(code)), x, y + size, p)
    }

    companion object {
        private val LEFT = Hue(0xFF3C9F8D.toInt(), 0xFF1E7567.toInt(), 0, 0)
        private val SPENT = Hue(0xFFDC5C3D.toInt(), 0xFFB23A20.toInt(), 0, 0)

        /** How wide [s] comes out in [text], in dp. */
        fun width(context: Context, s: String, size: Float): Float =
            TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
                textSize = size * context.resources.configuration.fontScale.coerceIn(0.85f, 1.2f)
                typeface = Typeface.create("sans-serif", Typeface.NORMAL)
            }.measureText(s)

        private var font: Typeface? = null

        /** The app's own icon font, so a habit looks the same out here. */
        private fun icons(context: Context): Typeface? = font ?: try {
            Typeface.createFromAsset(context.assets, "flutter_assets/fonts/MaterialIcons-Regular.otf")
                .also { font = it }
        } catch (_: Exception) {
            null
        }

        private fun draw(context: Context, dark: Boolean, w: Float, h: Float, art: WidgetArt.() -> Unit): Bitmap {
            val night = if (dark) Configuration.UI_MODE_NIGHT_YES else Configuration.UI_MODE_NIGHT_NO
            val config = Configuration(context.resources.configuration).apply {
                uiMode = (uiMode and Configuration.UI_MODE_NIGHT_MASK.inv()) or night
            }
            val density = context.resources.displayMetrics.density
            val bitmap = Bitmap.createBitmap(
                (w * density).toInt().coerceAtLeast(1),
                (h * density).toInt().coerceAtLeast(1),
                Bitmap.Config.ARGB_8888,
            )
            bitmap.density = context.resources.displayMetrics.densityDpi
            val canvas = Canvas(bitmap).apply { scale(density, density) }
            WidgetArt(context.createConfigurationContext(config), dark, canvas).art()
            return bitmap
        }

        /**
         * Puts a drawing in an image view. A picture doesn't follow the dark
         * theme on its own, so Android 12 and later get one for each.
         */
        fun set(views: RemoteViews, id: Int, context: Context, w: Float, h: Float, art: WidgetArt.() -> Unit) {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                views.setIcon(
                    id,
                    "setImageIcon",
                    Icon.createWithBitmap(draw(context, false, w, h, art)),
                    Icon.createWithBitmap(draw(context, true, w, h, art)),
                )
            } else {
                val dark = context.resources.configuration.uiMode and
                    Configuration.UI_MODE_NIGHT_MASK == Configuration.UI_MODE_NIGHT_YES
                views.setImageViewBitmap(id, draw(context, dark, w, h, art))
            }
        }
    }
}
