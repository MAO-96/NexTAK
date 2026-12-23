package app.nextak.nextak

import android.Manifest
import android.app.ActivityManager
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var shareChannel: MethodChannel? = null
    private var heading: HeadingStream? = null

    /** 啟動 App 的 Intent（Dart 準備好後以 take 取走其中的分享）。 */
    private var launchIntent: Intent? = null

    /** 程序被系統回收後重建、或從「最近使用」重開時，啟動 Intent 是舊的分享，不再匯入一次。 */
    private var staleLaunch = false

    override fun onCreate(savedInstanceState: Bundle?) {
        staleLaunch = savedInstanceState != null ||
            (intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY) != 0
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        // 分享或開啟到 NexTAK 的地圖來源（lib/map/share_inbox.dart）。
        launchIntent = if (staleLaunch) null else intent
        shareChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "app.nextak/share")
            .apply {
                setMethodCallHandler { call, result ->
                    when (call.method) {
                        "take" -> {
                            val start = launchIntent
                            launchIntent = null
                            // 複製大檔要時間，不佔用主執行緒。
                            Thread {
                                val item = readShare(start)
                                runOnUiThread { result.success(item) }
                            }.start()
                        }
                        else -> result.notImplemented()
                    }
                }
            }
        // 加入場次前的檢查、電量與分享邀請（lib/room/device_status.dart）。
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "app.nextak/device")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "status" -> result.success(DeviceStatus.read(applicationContext))
                    "battery" -> result.success(DeviceStatus.battery(applicationContext))
                    "open" -> result.success(DeviceStatus.open(this, call.argument<String>("what") ?: ""))
                    "share" -> result.success(DeviceStatus.share(this, call.argument<String>("text") ?: ""))
                    else -> result.notImplemented()
                }
            }
        // 背景連線前景服務（lib/background/link_service.dart）。
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "app.nextak/link_service")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "start" -> {
                        requestNotificationPermission()
                        result.success(
                            LinkService.start(
                                applicationContext,
                                title = call.argument<String>("title") ?: "NexTAK",
                                text = call.argument<String>("text") ?: "",
                                channelName = call.argument<String>("channel") ?: "NexTAK",
                                location = call.argument<Boolean>("location") ?: false,
                                device = call.argument<Boolean>("device") ?: false,
                            ),
                        )
                    }
                    "stop" -> {
                        LinkService.stop(applicationContext)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        // 背景系統通知（lib/background/alerts.dart，ROADMAP 1.17）。
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "app.nextak/alerts")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "show" -> {
                        AlertNotifications.show(
                            applicationContext,
                            kind = call.argument<String>("kind") ?: "chat",
                            id = call.argument<Int>("id") ?: 0,
                            title = call.argument<String>("title") ?: "NexTAK",
                            body = call.argument<String>("body") ?: "",
                            channelName = call.argument<String>("channel") ?: "NexTAK",
                        )
                        result.success(null)
                    }
                    "cancel" -> {
                        AlertNotifications.cancel(applicationContext, call.argument<Int>("id") ?: 0)
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        // 清除本機資料（lib/settings/wipe.dart，ROADMAP 1.6）：等同系統「清除儲存空間」，完成後系統結束 App。
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "app.nextak/wipe")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "clearAll" -> {
                        LinkService.stop(applicationContext)
                        val am = getSystemService(ACTIVITY_SERVICE) as ActivityManager
                        result.success(am.clearApplicationUserData())
                    }
                    else -> result.notImplemented()
                }
            }
        // 手機朝向，給導航方向箭頭（lib/nav/heading.dart）。
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, "app.nextak/heading")
            .setStreamHandler(HeadingStream(this).also { heading = it })
        // App 內更新（lib/update/，ADR-024）。
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "app.nextak/updater")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "info" -> result.success(UpdateInstaller.info(applicationContext))
                    "install" -> {
                        val path = call.argument<String>("path")
                        val sha256 = call.argument<String>("sha256")
                        if (path == null || sha256 == null) {
                            result.error("bad_args", null, null)
                        } else {
                            // 計算 SHA-256 與讀取 APK 需要時間，不佔用主執行緒。
                            Thread {
                                val status = UpdateInstaller.install(this, path, sha256)
                                runOnUiThread { result.success(status) }
                            }.start()
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        if ((intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY) != 0) return
        Thread {
            val item = readShare(intent) ?: return@Thread
            runOnUiThread { shareChannel?.invokeMethod("shared", item) }
        }.start()
    }

    /** 同一個 Intent 只處理一次（例如設定變更後 Activity 重建）。 */
    @Synchronized
    private fun readShare(intent: Intent?): Map<String, String>? {
        if (intent == null || intent.getBooleanExtra("nextak_share_done", false)) return null
        intent.putExtra("nextak_share_done", true)
        return ShareInbox.read(applicationContext, intent)
    }

    override fun onDestroy() {
        heading?.stop()
        // Activity 結束（不是設定變更）時 Flutter 引擎也結束，連線跟著中斷，常駐通知要一起收掉。
        if (!isChangingConfigurations) LinkService.stop(applicationContext)
        super.onDestroy()
    }

    /** Android 13 起常駐通知需要通知權限；不給也能在背景運作，只是通知列看不到。只問一次。 */
    private fun requestNotificationPermission() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) return
        if (checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED) return
        val prefs = getSharedPreferences("link_service", MODE_PRIVATE)
        if (prefs.getBoolean("asked_notifications", false)) return
        prefs.edit().putBoolean("asked_notifications", true).apply()
        requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 0)
    }
}
