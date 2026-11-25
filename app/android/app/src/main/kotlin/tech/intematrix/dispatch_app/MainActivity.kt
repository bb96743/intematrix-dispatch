package tech.intematrix.dispatch_app

import android.Manifest
import android.content.Context
import android.content.pm.PackageManager
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * 只为到场打卡服务的一个极小定位桥。
 *
 * 不引第三方定位插件：Flutter 的定位库大多带 Google Play 服务依赖，政企内网机型跑不起来。
 * 这里直接用系统 LocationManager，GPS + 网络双 provider，谁的精度够用就用谁；
 * 15 秒拿不到就报超时，让前端走手动录入兜底。
 */
class MainActivity : FlutterActivity() {

    private val channelName = "tech.intematrix.dispatch/location"
    private val requestCode = 1001

    private val handler = Handler(Looper.getMainLooper())

    private var permissionResult: MethodChannel.Result? = null
    private var fixResult: MethodChannel.Result? = null
    private var best: Location? = null
    private var locationManager: LocationManager? = null

    private val timeoutTask = Runnable { deliver() }

    private val listener = object : LocationListener {
        override fun onLocationChanged(location: Location) {
            consider(location)
        }

        override fun onProviderEnabled(provider: String) {}

        override fun onProviderDisabled(provider: String) {}
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "currentFix" -> requestFix(result)
                    else -> result.notImplemented()
                }
            }
    }

    private fun requestFix(result: MethodChannel.Result) {
        if (fixResult != null) {
            result.error("busy", "正在定位，请稍候", null)
            return
        }
        val fine = ContextCompat.checkSelfPermission(this, Manifest.permission.ACCESS_FINE_LOCATION)
        if (fine == PackageManager.PERMISSION_GRANTED) {
            startFix(result)
            return
        }
        if (permissionResult != null) {
            result.error("busy", "正在申请定位权限", null)
            return
        }
        permissionResult = result
        ActivityCompat.requestPermissions(
            this,
            arrayOf(Manifest.permission.ACCESS_FINE_LOCATION, Manifest.permission.ACCESS_COARSE_LOCATION),
            requestCode
        )
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != this.requestCode) {
            return
        }
        val pending = permissionResult ?: return
        permissionResult = null
        val granted = grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
        if (granted) {
            startFix(pending)
        } else {
            pending.error("permission_denied", "未获得定位权限，可在系统设置里为「上门维修师傅端」开启定位", null)
        }
    }

    private fun startFix(result: MethodChannel.Result) {
        val lm = getSystemService(Context.LOCATION_SERVICE) as? LocationManager
        if (lm == null) {
            result.error("unavailable", "本机不支持定位", null)
            return
        }
        val providers = listOf(LocationManager.GPS_PROVIDER, LocationManager.NETWORK_PROVIDER)
            .filter { runCatching { lm.isProviderEnabled(it) }.getOrDefault(false) }
        if (providers.isEmpty()) {
            result.error("disabled", "手机定位服务未开启，请打开 GPS 后重试", null)
            return
        }

        locationManager = lm
        fixResult = result
        best = null

        // 先要一次缓存定位：室内 GPS 常常长时间不出点，网络定位的旧点也比没有强
        providers.forEach { provider ->
            runCatching { lm.getLastKnownLocation(provider) }.getOrNull()?.let { consider(it) }
        }
        if (fixResult == null) {
            return
        }
        providers.forEach { provider ->
            runCatching { lm.requestLocationUpdates(provider, 1000L, 0f, listener, Looper.getMainLooper()) }
        }
        handler.postDelayed(timeoutTask, 15_000)
    }

    /** 精度够好（≤40m）立即返回，否则留着当前最优，等超时再交 */
    private fun consider(location: Location) {
        if (fixResult == null) {
            return
        }
        val current = best
        if (current == null || location.accuracy < current.accuracy) {
            best = location
        }
        if (location.accuracy <= 40f) {
            deliver()
        }
    }

    private fun deliver() {
        val result = fixResult ?: return
        fixResult = null
        handler.removeCallbacks(timeoutTask)
        locationManager?.let { lm -> runCatching { lm.removeUpdates(listener) } }
        val loc = best
        if (loc == null) {
            result.error("timeout", "15 秒内没有拿到定位，请到室外空旷处重试，或手动录入坐标", null)
            return
        }
        val mock = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            loc.isMock
        } else {
            @Suppress("DEPRECATION")
            loc.isFromMockProvider
        }
        result.success(
            mapOf(
                "lng" to loc.longitude,
                "lat" to loc.latitude,
                "accuracy" to loc.accuracy.toDouble(),
                "provider" to (loc.provider ?: ""),
                "mock" to mock,
                "time" to loc.time
            )
        )
    }

    override fun onDestroy() {
        handler.removeCallbacks(timeoutTask)
        locationManager?.let { lm -> runCatching { lm.removeUpdates(listener) } }
        fixResult = null
        permissionResult = null
        super.onDestroy()
    }
}
