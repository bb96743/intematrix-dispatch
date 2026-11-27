package tech.intematrix.dispatch_app

import android.Manifest
import android.app.Activity
import android.content.ClipData
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.content.pm.PackageManager
import android.location.Location
import android.location.LocationListener
import android.location.LocationManager
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File

/**
 * 两个原生小桥：定位（到场打卡）与相机（过程留证）。
 *
 * 不引第三方插件：Flutter 的定位/相机库大多带 Google Play 服务依赖，政企内网机型跑不起来。
 * 定位直接用系统 LocationManager；拍照直接调系统相机，拿到原图字节回给 Dart 侧烧水印。
 */
class MainActivity : FlutterActivity() {

    private val channelName = "tech.intematrix.dispatch/location"
    private val cameraChannelName = "tech.intematrix.dispatch/camera"
    private val storeChannelName = "tech.intematrix.dispatch/store"
    private val systemChannelName = "tech.intematrix.dispatch/system"
    private val requestCode = 1001
    private val captureRequestCode = 1002

    private val handler = Handler(Looper.getMainLooper())

    private var permissionResult: MethodChannel.Result? = null
    private var fixResult: MethodChannel.Result? = null
    private var best: Location? = null
    private var locationManager: LocationManager? = null

    private var captureResult: MethodChannel.Result? = null
    private var captureFile: File? = null
    private var captureUri: Uri? = null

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
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, cameraChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "capture" -> startCapture(result)
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, storeChannelName)
            .setMethodCallHandler { call, result ->
                val prefs = prefs()
                when (call.method) {
                    "get" -> result.success(prefs.getString(call.argument<String>("key"), null))
                    "put" -> {
                        val key = call.argument<String>("key")
                        val value = call.argument<String>("value")
                        if (key == null) {
                            result.error("bad_args", "缺少 key", null)
                        } else {
                            prefs.edit().putString(key, value).apply()
                            result.success(true)
                        }
                    }
                    "remove" -> {
                        prefs.edit().remove(call.argument<String>("key")).apply()
                        result.success(true)
                    }
                    "clear" -> {
                        prefs.edit().clear().apply()
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, systemChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "openMap" -> openMap(call, result)
                    "dial" -> dial(call, result)
                    "appVersion" -> result.success(
                        mapOf(
                            "versionName" to packageManager.getPackageInfo(packageName, 0).versionName,
                            "versionCode" to versionCodeCompat()
                        )
                    )
                    else -> result.notImplemented()
                }
            }
    }

    private fun prefs(): SharedPreferences =
        getSharedPreferences("dispatch_app", Context.MODE_PRIVATE)

    private fun versionCodeCompat(): Long {
        val info = packageManager.getPackageInfo(packageName, 0)
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            info.longVersionCode
        } else {
            @Suppress("DEPRECATION")
            info.versionCode.toLong()
        }
    }

    // ---------------------------------------------------------------- 导航与拨号

    /**
     * 用 geo: 协议调起系统地图选择器，用户装了高德 / 百度 / 腾讯地图就能直接选。
     * 不内嵌地图 SDK：各家都要申请 Key 并绑定包名签名，交付环境换了签名就失效。
     */
    private fun openMap(call: MethodCall, result: MethodChannel.Result) {
        val lat = call.argument<Double>("lat")
        val lng = call.argument<Double>("lng")
        val label = call.argument<String>("label") ?: ""
        if (lat == null || lng == null || (lat == 0.0 && lng == 0.0)) {
            result.error("no_coordinate", "该工单没有坐标，请复制地址后手动导航", null)
            return
        }
        val q = if (label.isBlank()) "$lat,$lng" else "$lat,$lng($label)"
        val uri = Uri.parse("geo:$lat,$lng?q=${Uri.encode(q)}")
        val intent = Intent(Intent.ACTION_VIEW, uri).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        if (intent.resolveActivity(packageManager) == null) {
            result.error("no_map_app", "本机没有安装地图应用，请复制地址后手动导航", null)
            return
        }
        try {
            startActivity(intent)
            result.success(true)
        } catch (e: Exception) {
            result.error("unavailable", e.message ?: "无法打开地图", null)
        }
    }

    private fun dial(call: MethodCall, result: MethodChannel.Result) {
        val phone = call.argument<String>("phone")?.trim().orEmpty()
        if (phone.isBlank()) {
            result.error("no_phone", "该工单没有联系电话", null)
            return
        }
        // 走拨号盘而不是直接 ACTION_CALL，避免申请 CALL_PHONE 这类敏感权限
        val intent = Intent(Intent.ACTION_DIAL, Uri.parse("tel:${Uri.encode(phone)}"))
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        try {
            startActivity(intent)
            result.success(true)
        } catch (e: Exception) {
            result.error("unavailable", e.message ?: "无法打开拨号盘", null)
        }
    }

    // ---------------------------------------------------------------- 相机

    /**
     * 调系统相机拍一张原图。输出走 FileProvider 的 content:// URI，
     * 直接给 file:// 会被 Android 7 以上的 StrictMode 拦下。
     */
    private fun startCapture(result: MethodChannel.Result) {
        if (captureResult != null) {
            result.error("busy", "相机正在使用中，请稍候", null)
            return
        }
        val intent = Intent(MediaStore.ACTION_IMAGE_CAPTURE)
        if (intent.resolveActivity(packageManager) == null) {
            result.error("no_camera", "本机没有可用的相机应用", null)
            return
        }
        val file = try {
            val dir = File(cacheDir, "evidence").apply { mkdirs() }
            File(dir, "cap_${System.currentTimeMillis()}.jpg")
        } catch (e: Exception) {
            result.error("unavailable", e.message ?: "无法创建临时文件", null)
            return
        }
        val uri = try {
            FileProvider.getUriForFile(this, "$packageName.fileprovider", file)
        } catch (e: Exception) {
            result.error("unavailable", e.message ?: "无法准备拍照地址", null)
            return
        }
        intent.putExtra(MediaStore.EXTRA_OUTPUT, uri)
        intent.addFlags(Intent.FLAG_GRANT_WRITE_URI_PERMISSION or Intent.FLAG_GRANT_READ_URI_PERMISSION)
        intent.clipData = ClipData.newRawUri("evidence", uri)

        captureResult = result
        captureFile = file
        captureUri = uri
        try {
            startActivityForResult(intent, captureRequestCode)
        } catch (e: Exception) {
            clearCapture()
            file.delete()
            result.error("unavailable", e.message ?: "无法启动相机", null)
        }
    }

    private fun clearCapture() {
        captureResult = null
        captureFile = null
        captureUri = null
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != captureRequestCode) {
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        val result = captureResult ?: return
        val file = captureFile
        clearCapture()
        if (resultCode != Activity.RESULT_OK) {
            file?.delete()
            result.error("cancelled", "已取消拍照", null)
            return
        }
        val bytes = try {
            file?.readBytes()
        } catch (e: Exception) {
            null
        }
        file?.delete()
        if (bytes == null || bytes.isEmpty()) {
            result.error("empty", "没有拿到照片，请重试", null)
            return
        }
        result.success(
            mapOf(
                "bytes" to bytes,
                "size" to bytes.size
            )
        )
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
        // 页面被销毁时临时文件不留垃圾
        captureFile?.delete()
        clearCapture()
        super.onDestroy()
    }
}
