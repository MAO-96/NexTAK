package app.nextak.nextak

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build

/**
 * App 不在前景時的系統通知（lib/background/alerts.dart，ROADMAP 1.17）：
 * 緊急求救、電子圍籬、聊天各一個通知頻道，使用者可在系統設定分別關閉。
 * 通知權限沿用背景連線服務啟動時的請求（Android 13 起）。
 */
object AlertNotifications {
    private const val CHANNEL_EMERGENCY = "nextak_emergency"
    private const val CHANNEL_GEOFENCE = "nextak_geofence"
    private const val CHANNEL_CHAT = "nextak_chat"

    fun show(context: Context, kind: String, id: Int, title: String, body: String, channelName: String) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
        ) {
            return
        }
        val nm = context.getSystemService(NotificationManager::class.java)
        val channelId = when (kind) {
            "emergency" -> CHANNEL_EMERGENCY
            "geofence" -> CHANNEL_GEOFENCE
            else -> CHANNEL_CHAT
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val importance = if (channelId == CHANNEL_CHAT) {
                NotificationManager.IMPORTANCE_DEFAULT
            } else {
                NotificationManager.IMPORTANCE_HIGH
            }
            val channel = NotificationChannel(channelId, channelName, importance)
            if (channelId == CHANNEL_EMERGENCY) {
                channel.enableVibration(true)
                channel.vibrationPattern = longArrayOf(0, 600, 300, 600, 300, 600)
            }
            // 已存在的頻道只會更新名稱（跟著介面語言），使用者改過的設定不受影響。
            nm.createNotificationChannel(channel)
        }
        val open = context.packageManager.getLaunchIntentForPackage(context.packageName)?.apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(context, channelId)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context).apply {
                setPriority(
                    if (channelId == CHANNEL_CHAT) Notification.PRIORITY_DEFAULT else Notification.PRIORITY_HIGH,
                )
                setDefaults(Notification.DEFAULT_ALL)
            }
        }
        builder
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(Notification.BigTextStyle().bigText(body))
            .setAutoCancel(true)
            .setShowWhen(true)
            .setCategory(
                when (channelId) {
                    CHANNEL_EMERGENCY -> Notification.CATEGORY_ALARM
                    CHANNEL_CHAT -> Notification.CATEGORY_MESSAGE
                    else -> Notification.CATEGORY_EVENT
                },
            )
        // 鎖定畫面只顯示種類（頻道名稱），不顯示聊天內容、呼號與圍籬名稱。
        builder.setVisibility(Notification.VISIBILITY_PRIVATE)
        val publicBuilder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(context, channelId)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(context)
        }
        builder.setPublicVersion(
            publicBuilder
                .setSmallIcon(R.mipmap.ic_launcher)
                .setContentTitle("NexTAK")
                .setContentText(channelName)
                .build(),
        )
        if (open != null) {
            builder.setContentIntent(
                PendingIntent.getActivity(
                    context,
                    id,
                    open,
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
                ),
            )
        }
        nm.notify(id, builder.build())
    }

    fun cancel(context: Context, id: Int) {
        context.getSystemService(NotificationManager::class.java).cancel(id)
    }
}
