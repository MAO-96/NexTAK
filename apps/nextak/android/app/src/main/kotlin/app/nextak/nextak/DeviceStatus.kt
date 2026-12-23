package app.nextak.nextak

import android.Manifest
import android.app.Activity
import android.app.NotificationManager
import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.location.LocationManager
import android.net.Uri
import android.os.BatteryManager
import android.os.Build
import android.os.PowerManager
import android.provider.Settings

/** 加入場次前的手機狀態檢查（lib/room/device_status.dart）。只讀取狀態並開啟系統設定頁，不自行更改設定。 */
object DeviceStatus {
    fun read(context: Context): Map<String, Any> {
        fun granted(p: String) = context.checkSelfPermission(p) == PackageManager.PERMISSION_GRANTED
        val fine = granted(Manifest.permission.ACCESS_FINE_LOCATION)
        val location = context.getSystemService(LocationManager::class.java)
        val gps = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            location.isLocationEnabled
        } else {
            location.isProviderEnabled(LocationManager.GPS_PROVIDER)
        }
        val power = context.getSystemService(PowerManager::class.java)
        return mapOf(
            "location" to (fine || granted(Manifest.permission.ACCESS_COARSE_LOCATION)),
            "precise" to fine,
            "gps" to gps,
            "notifications" to context.getSystemService(NotificationManager::class.java).areNotificationsEnabled(),
            "unrestricted" to power.isIgnoringBatteryOptimizations(context.packageName),
            "powerSave" to power.isPowerSaveMode,
        )
    }

    /** 電量百分比；讀不到時為 null。 */
    fun battery(context: Context): Int? =
        context.getSystemService(BatteryManager::class.java)
            .getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY)
            .takeIf { it in 0..100 }

    fun open(activity: Activity, what: String): Boolean {
        val app = Uri.fromParts("package", activity.packageName, null)
        val details = Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, app)
        val intent = when (what) {
            "gps" -> Intent(Settings.ACTION_LOCATION_SOURCE_SETTINGS)
            "notifications" -> Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                .putExtra(Settings.EXTRA_APP_PACKAGE, activity.packageName)
            "battery" -> Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS)
            "powerSave" -> Intent(Settings.ACTION_BATTERY_SAVER_SETTINGS)
            else -> details
        }
        // 有些廠牌沒有對應的設定頁，改開 App 資訊頁。
        return start(activity, intent) || start(activity, details)
    }

    /** 開啟系統分享選單。 */
    fun share(activity: Activity, text: String): Boolean = start(
        activity,
        Intent.createChooser(
            Intent(Intent.ACTION_SEND).setType("text/plain").putExtra(Intent.EXTRA_TEXT, text),
            null,
        ),
    )

    private fun start(activity: Activity, intent: Intent): Boolean = try {
        activity.startActivity(intent)
        true
    } catch (e: ActivityNotFoundException) {
        false
    }
}
