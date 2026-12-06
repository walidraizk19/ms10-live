package com.ms10live.ms10_live

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.os.Build
import androidx.core.app.NotificationCompat
import androidx.core.app.NotificationManagerCompat
import com.google.firebase.messaging.FirebaseMessagingService
import com.google.firebase.messaging.RemoteMessage
import java.net.HttpURLConnection
import java.net.URL
import java.util.concurrent.Executors

/**
 * Receives the data-only pushes and does the whole job itself: picks the clip,
 * plays it, and builds the notification. Nothing here needs the Flutter engine,
 * so it works with the app closed.
 */
class Ms10MessagingService : FirebaseMessagingService() {

    private val worker = Executors.newSingleThreadExecutor()

    override fun onMessageReceived(msg: RemoteMessage) {
        val d = msg.data
        if (d.isEmpty()) return
        val type = (d["type"] ?: "goal").lowercase()
        if (!enabled(type)) return
        SoundPlayer.play(applicationContext, type)
        val photo = d["photo"]
        worker.execute { post(type, d, fetchBitmap(photo)) }
    }

    override fun onDestroy() {
        worker.shutdown()
        super.onDestroy()
    }

    // ---- preferences written by the app ----

    private fun enabled(type: String): Boolean {
        val sp = getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        return sp.getBoolean("flutter.notif_${type}_enabled", true)
    }

    // ---- notification ----

    private fun post(type: String, d: Map<String, String>, photo: Bitmap?) {
        val headline = d["title"]?.takeIf { it.isNotBlank() } ?: labelFor(type)
        val player = d["player"]?.takeIf { it.isNotBlank() }
        val total = d["season_total"]?.takeIf { it.isNotBlank() && it != "0" }
        val body = when {
            player != null && total != null ->
                "$player — هدفه الـ$total في الموسم"
            player != null -> player
            else -> d["body"] ?: ""
        }
        val score = d["score"]?.takeIf { it.isNotBlank() }

        val channelId = channelFor(type)
        val builder = NotificationCompat.Builder(this, channelId)
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(headline)
            .setContentText(body)
            .setAutoCancel(true)
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .setCategory(NotificationCompat.CATEGORY_EVENT)
            .setContentIntent(openApp())
            .setWhen(System.currentTimeMillis())
        if (score != null) builder.setSubText(score)

        // 365's shape: headline, the player and his season tally, the score under
        // it, the photo as the big picture. Without a photo it is a plain
        // notification with the same words, never a broken or guessed image.
        if (photo != null) {
            builder.setStyle(
                NotificationCompat.BigPictureStyle()
                    .bigPicture(photo)
                    .bigLargeIcon(null as Bitmap?)
            )
            builder.setLargeIcon(photo)
        } else {
            builder.setStyle(NotificationCompat.BigTextStyle().bigText(body))
        }

        try {
            if (!NotificationManagerCompat.from(this).areNotificationsEnabled()) return
            NotificationManagerCompat.from(this).notify(idFor(type), builder.build())
        } catch (_: SecurityException) {
            // POST_NOTIFICATIONS not granted: nothing to show, the sound already played.
        } catch (_: Exception) {
        }
    }

    private fun openApp(): PendingIntent {
        val i = Intent(this, MainActivity::class.java).apply {
            flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val flags = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M)
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        else PendingIntent.FLAG_UPDATE_CURRENT
        return PendingIntent.getActivity(this, 0, i, flags)
    }

    private fun idFor(type: String): Int = when (type) {
        "goal" -> 1001
        "yellow" -> 1002
        "red" -> 1003
        "offside" -> 1004
        "penalty" -> 1005
        "var" -> 1006
        "fulltime" -> 1007
        else -> 1100
    }

    private fun labelFor(type: String): String = when (type) {
        "goal" -> "هدف!"
        "yellow" -> "كارت أصفر"
        "red" -> "كارت أحمر"
        "offside" -> "تسلل"
        "penalty" -> "ضربة جزاء"
        "var" -> "مراجعة VAR"
        "fulltime" -> "نهاية الماتش"
        else -> "MS10 Live"
    }

    /** One channel per event type, every one of them silent: the clip is the sound. */
    private fun channelFor(type: String): String {
        val id = "ms10_$type"
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val nm = getSystemService(NotificationManager::class.java)
            if (nm.getNotificationChannel(id) == null) {
                val ch = NotificationChannel(id, labelFor(type), NotificationManager.IMPORTANCE_HIGH)
                ch.setSound(null, null)
                ch.enableVibration(false)
                ch.enableLights(false)
                ch.setShowBadge(true)
                nm.createNotificationChannel(ch)
            }
        }
        return id
    }

    // ---- photo ----

    /** Off the main thread, five seconds at most, and any failure just means no photo. */
    private fun fetchBitmap(urlStr: String?): Bitmap? {
        if (urlStr.isNullOrBlank()) return null
        if (!urlStr.startsWith("https://")) return null
        var conn: HttpURLConnection? = null
        return try {
            conn = (URL(urlStr).openConnection() as HttpURLConnection).apply {
                connectTimeout = 5000
                readTimeout = 5000
                instanceFollowRedirects = true
                requestMethod = "GET"
            }
            val code = conn.responseCode
            if (code !in 200..299) return null
            val bytes = conn.inputStream.use { it.readBytes() }
            if (bytes.size > 4 * 1024 * 1024) return null
            BitmapFactory.decodeByteArray(bytes, 0, bytes.size)
        } catch (_: Exception) {
            null
        } finally {
            try { conn?.disconnect() } catch (_: Exception) {}
        }
    }
}
