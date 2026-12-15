package app.nextak.nextak

import android.Manifest
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.IBinder
import android.os.PowerManager

/**
 * 背景連線前景服務：TAK Server 或 Meshtastic 電台連線時常駐，讓 App 進入背景或鎖屏後
 * 仍持續回報位置、收發訊息（docs/SETUP.md §4.3）。
 *
 * 連線與協定都在 Flutter／Rust 端；本服務只負責讓系統不凍結、不回收 App 程序：
 * 前景服務（location／connectedDevice）＋ partial wake lock（鎖屏時計時器照常觸發）。
 * 通知文字由 Dart 端依介面語言提供（ADR-017）。
 */
class LinkService : Service() {
    private var wakeLock: PowerManager.WakeLock? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val title = intent?.getStringExtra(EXTRA_TITLE) ?: "NexTAK"
        val text = intent?.getStringExtra(EXTRA_TEXT) ?: ""
        val channelName = intent?.getStringExtra(EXTRA_CHANNEL) ?: "NexTAK"
        val types = intent?.getIntExtra(EXTRA_TYPES, 0) ?: 0
        ensureChannel(channelName)
        val notification = buildNotification(title, text)
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                startForeground(NOTIFICATION_ID, notification, types)
            } else {
                startForeground(NOTIFICATION_ID, notification)
            }
        } catch (e: RuntimeException) {
            // 權限不足或系統不允許從背景啟動：放棄常駐，App 仍可在前景運作。
            stopSelf()
            return START_NOT_STICKY
        }
        instance = this
        currentTypes = types
        running = true
        acquireWakeLock()
        // 程序被系統回收後不自動重啟：連線狀態在 Dart 端，重啟服務本身沒有用。
        return START_NOT_STICKY
    }

    override fun onTaskRemoved(rootIntent: Intent?) {
        // 使用者從最近使用的 App 滑掉 NexTAK：Flutter 引擎隨之結束，服務一起停止。
        stopSelf()
        super.onTaskRemoved(rootIntent)
    }

    override fun onDestroy() {
        running = false
        instance = null
        wakeLock?.let { if (it.isHeld) it.release() }
        wakeLock = null
        super.onDestroy()
    }

    /** 只更新通知文字（服務已在執行、類型不變時，不必重新啟動前景服務）。 */
    private fun update(title: String, text: String) {
        getSystemService(NotificationManager::class.java)
            .notify(NOTIFICATION_ID, buildNotification(title, text))
    }

    private fun acquireWakeLock() {
        if (wakeLock?.isHeld == true) return
        val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
        wakeLock = pm.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "NexTAK:links").apply {
            setReferenceCounted(false)
            acquire()
        }
    }

    private fun ensureChannel(name: String) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val nm = getSystemService(NotificationManager::class.java)
        // 低重要性：常駐通知不發出聲音、不跳出。
        val channel = NotificationChannel(CHANNEL_ID, name, NotificationManager.IMPORTANCE_LOW)
        channel.setShowBadge(false)
        nm.createNotificationChannel(channel)
    }

    private fun buildNotification(title: String, text: String): Notification {
        val open = packageManager.getLaunchIntentForPackage(packageName)?.apply {
            flags = Intent.FLAG_ACTIVITY_SINGLE_TOP or Intent.FLAG_ACTIVITY_CLEAR_TOP
        }
        val pending = open?.let {
            PendingIntent.getActivity(
                this,
                0,
                it,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
            )
        }
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Notification.Builder(this, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }
        builder
            .setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle(title)
            .setContentText(text)
            .setOngoing(true)
            .setShowWhen(false)
            .setCategory(Notification.CATEGORY_SERVICE)
        if (pending != null) builder.setContentIntent(pending)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            builder.setForegroundServiceBehavior(Notification.FOREGROUND_SERVICE_IMMEDIATE)
        }
        return builder.build()
    }

    companion object {
        private const val CHANNEL_ID = "nextak_links"
        private const val NOTIFICATION_ID = 1001
        private const val EXTRA_TITLE = "title"
        private const val EXTRA_TEXT = "text"
        private const val EXTRA_CHANNEL = "channel"
        private const val EXTRA_TYPES = "types"

        @Volatile
        var running = false
            private set

        @Volatile
        private var instance: LinkService? = null

        @Volatile
        private var currentTypes = 0

        /**
         * 啟動或更新服務。回傳實際使用的前景服務類型是否可用：
         * 兩種類型都沒有對應權限時不啟動（Android 14 起會拒絕），回傳 false。
         */
        fun start(
            context: Context,
            title: String,
            text: String,
            channelName: String,
            location: Boolean,
            device: Boolean,
        ): Boolean {
            var types = 0
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                if (location && hasLocation(context)) {
                    types = types or ServiceInfo.FOREGROUND_SERVICE_TYPE_LOCATION
                }
                if (device && hasBluetooth(context)) {
                    types = types or ServiceInfo.FOREGROUND_SERVICE_TYPE_CONNECTED_DEVICE
                }
                if (types == 0) return false
            }
            val current = instance
            if (running && current != null && (types and currentTypes) == types) {
                current.update(title, text)
                return true
            }
            val intent = Intent(context, LinkService::class.java)
                .putExtra(EXTRA_TITLE, title)
                .putExtra(EXTRA_TEXT, text)
                .putExtra(EXTRA_CHANNEL, channelName)
                .putExtra(EXTRA_TYPES, types)
            return try {
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                    context.startForegroundService(intent)
                } else {
                    context.startService(intent)
                }
                true
            } catch (e: RuntimeException) {
                // Android 12 起不允許從背景啟動前景服務（例如在背景時才重新連線）。
                false
            }
        }

        fun stop(context: Context) {
            context.stopService(Intent(context, LinkService::class.java))
        }

        private fun granted(context: Context, permission: String) =
            context.checkSelfPermission(permission) == PackageManager.PERMISSION_GRANTED

        private fun hasLocation(context: Context) =
            granted(context, Manifest.permission.ACCESS_FINE_LOCATION) ||
                granted(context, Manifest.permission.ACCESS_COARSE_LOCATION)

        private fun hasBluetooth(context: Context) =
            Build.VERSION.SDK_INT < Build.VERSION_CODES.S ||
                granted(context, Manifest.permission.BLUETOOTH_CONNECT)
    }
}
