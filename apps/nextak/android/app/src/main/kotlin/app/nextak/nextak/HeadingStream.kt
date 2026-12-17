package app.nextak.nextak

import android.app.Activity
import android.content.Context
import android.hardware.GeomagneticField
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.os.Build
import android.view.Surface
import io.flutter.plugin.common.EventChannel

/**
 * 手機朝向（真北方位角，0–360°，順時針）給導航方向箭頭（lib/nav/heading.dart）。
 * 用系統融合的旋轉向量感測器；依螢幕方向（直式、橫式）換算，手機立起來看螢幕時改用
 * 螢幕背面朝向計算，並依 Dart 傳來的位置加上磁偏角。只在有人聽時才開感測器。
 */
class HeadingStream(private val activity: Activity) : EventChannel.StreamHandler, SensorEventListener {
    private val sensors = activity.getSystemService(Context.SENSOR_SERVICE) as SensorManager
    private var sink: EventChannel.EventSink? = null
    private var declination = 0f
    private var last = Double.NaN
    private var lastAt = 0L
    private val rotation = FloatArray(9)
    private val remapped = FloatArray(9)
    private val orientation = FloatArray(3)

    override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
        val sensor = sensors.getDefaultSensor(Sensor.TYPE_ROTATION_VECTOR)
        if (sensor == null) {
            events.endOfStream()
            return
        }
        val args = arguments as? Map<*, *>
        val lat = (args?.get("lat") as? Number)?.toFloat()
        val lon = (args?.get("lon") as? Number)?.toFloat()
        declination = if (lat != null && lon != null) {
            GeomagneticField(lat, lon, 0f, System.currentTimeMillis()).declination
        } else {
            0f
        }
        sink = events
        sensors.registerListener(this, sensor, SensorManager.SENSOR_DELAY_UI)
    }

    override fun onCancel(arguments: Any?) = stop()

    /** Activity 結束時也呼叫，確保感測器一定關掉。 */
    fun stop() {
        sensors.unregisterListener(this)
        sink = null
    }

    override fun onSensorChanged(event: SensorEvent) {
        val out = sink ?: return
        SensorManager.getRotationMatrixFromVector(rotation, event.values)
        val screen = displayRotation()
        // 平拿：以螢幕上方為前。
        remap(screen, upright = false)
        SensorManager.getOrientation(remapped, orientation)
        // 立起來（傾斜超過 45°）時平拿的方位角不穩，改用螢幕背面的朝向。
        if (Math.abs(Math.toDegrees(orientation[1].toDouble())) > 45.0) {
            remap(screen, upright = true)
            SensorManager.getOrientation(remapped, orientation)
        }
        val deg = (Math.toDegrees(orientation[0].toDouble()) + declination + 720.0) % 360.0
        val now = System.currentTimeMillis()
        // 變化小於 1° 且不到 0.5 秒時不送，省電也省 UI 重繪。
        val diff = if (last.isNaN()) 360.0 else Math.abs(((deg - last + 540.0) % 360.0) - 180.0)
        if (diff < 1.0 && now - lastAt < 500) return
        last = deg
        lastAt = now
        out.success(deg)
    }

    private fun remap(screen: Int, upright: Boolean) {
        val (x, y) = if (upright) {
            when (screen) {
                Surface.ROTATION_90 -> SensorManager.AXIS_Z to SensorManager.AXIS_MINUS_X
                Surface.ROTATION_180 -> SensorManager.AXIS_MINUS_X to SensorManager.AXIS_MINUS_Z
                Surface.ROTATION_270 -> SensorManager.AXIS_MINUS_Z to SensorManager.AXIS_X
                else -> SensorManager.AXIS_X to SensorManager.AXIS_Z
            }
        } else {
            when (screen) {
                Surface.ROTATION_90 -> SensorManager.AXIS_Y to SensorManager.AXIS_MINUS_X
                Surface.ROTATION_180 -> SensorManager.AXIS_MINUS_X to SensorManager.AXIS_MINUS_Y
                Surface.ROTATION_270 -> SensorManager.AXIS_MINUS_Y to SensorManager.AXIS_X
                else -> SensorManager.AXIS_X to SensorManager.AXIS_Y
            }
        }
        SensorManager.remapCoordinateSystem(rotation, x, y, remapped)
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {}

    @Suppress("DEPRECATION")
    private fun displayRotation(): Int =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            activity.display?.rotation ?: Surface.ROTATION_0
        } else {
            activity.windowManager.defaultDisplay.rotation
        }
}
