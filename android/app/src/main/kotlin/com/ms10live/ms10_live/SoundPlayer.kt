package com.ms10live.ms10_live

import android.content.Context
import android.media.AudioAttributes
import android.media.MediaPlayer

/**
 * Plays the event sound the app ships inside the APK.
 *
 * The clips are raw resources, not notification channel sounds: the channel stays
 * silent and this player makes the noise, so the app controls the sound itself
 * and can play it for a test button as well as for a real push.
 */
object SoundPlayer {
    private var player: MediaPlayer? = null

    private fun rawFor(type: String): Int? = when (type) {
        "goal" -> R.raw.goal
        "yellow" -> R.raw.yellow
        "red" -> R.raw.red
        "offside" -> R.raw.offside
        "penalty" -> R.raw.penalty
        "var" -> R.raw.var_alert
        "fulltime" -> R.raw.fulltime
        else -> null
    }

    @Synchronized
    fun play(ctx: Context, type: String) {
        val res = rawFor(type) ?: return
        stop()
        try {
            val p = MediaPlayer.create(ctx, res) ?: return
            p.setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_NOTIFICATION_EVENT)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build()
            )
            p.setOnCompletionListener { mp -> try { mp.release() } catch (_: Exception) {} }
            p.start()
            player = p
        } catch (_: Exception) {
            // A sound that fails to play must never take the notification down with it.
        }
    }

    @Synchronized
    fun stop() {
        try {
            player?.let { if (it.isPlaying) it.stop(); it.release() }
        } catch (_: Exception) {
        }
        player = null
    }
}
