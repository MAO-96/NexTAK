package app.nextak.nextak

import android.Manifest
import android.content.pm.PackageManager
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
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
    }

    override fun onDestroy() {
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
