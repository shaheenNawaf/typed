package com.z4yed.typed

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.SoundPool
import io.flutter.FlutterInjector
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/// Plays the introduction's short sounds (lib/utils/intro_sound.dart).
/// They count as interface sounds: they follow the phone's own switch
/// (nothing on silent or vibrate) and leave music playing.
class SoundBox(private val context: Context, messenger: BinaryMessenger) {
    private val audio = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
    private var pool: SoundPool? = null
    private val ids = mutableMapOf<String, Int>()

    init {
        MethodChannel(messenger, "com.z4yed.typed/sound").setMethodCallHandler { call, result ->
            when (call.method) {
                "open" -> {
                    open(call.arguments<List<String>>().orEmpty())
                    result.success(null)
                }
                "play" -> {
                    play(
                        call.argument<String>("name").orEmpty(),
                        call.argument<Double>("volume")?.toFloat() ?: 0f,
                        call.argument<Double>("rate")?.toFloat() ?: 1f,
                    )
                    result.success(null)
                }
                "close" -> {
                    close()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun open(names: List<String>) {
        close()
        val pool = SoundPool.Builder()
            .setMaxStreams(5)
            .setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ASSISTANCE_SONIFICATION)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build(),
            )
            .build()
        val loader = FlutterInjector.instance().flutterLoader()
        for (name in names) {
            context.assets.openFd(loader.getLookupKeyForAsset("assets/sounds/$name.wav")).use {
                ids[name] = pool.load(it, 1)
            }
        }
        this.pool = pool
    }

    private fun play(name: String, volume: Float, rate: Float) {
        if (audio.ringerMode != AudioManager.RINGER_MODE_NORMAL) return
        val id = ids[name] ?: return
        val v = volume.coerceIn(0f, 1f)
        pool?.play(id, v, v, 1, 0, rate.coerceIn(0.5f, 2f))
    }

    fun close() {
        pool?.release()
        pool = null
        ids.clear()
    }
}
