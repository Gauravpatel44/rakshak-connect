package com.gaurav.rakshak_connect

import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.media.Ringtone
import android.media.RingtoneManager
import android.os.Build
import android.os.Bundle
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import android.Manifest
import android.content.pm.PackageManager
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.net.Uri
import android.os.BatteryManager
import android.os.PowerManager
import android.provider.Settings
import android.view.WindowManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * MainActivity
 *
 * Dynamic Lock Screen & Screen Wake Control:
 *   Exposes setLockScreenVisibility via MethodChannel so lock screen flags
 *   are only active when an incoming fake call is presented, preventing
 *   unauthorized access to the rest of the application.
 *
 * Robust System Ringtone & Audio Attributes:
 *   - API 28+: Ringtone with USAGE_NOTIFICATION_RINGTONE & CONTENT_TYPE_SONIFICATION
 *   - API 26-27: MediaPlayer with USAGE_NOTIFICATION_RINGTONE (binds to STREAM_RING, not STREAM_MUSIC)
 *
 * Native Hardware Vibration:
 *   Vibrates with a realistic 1s on / 1s off repeating call pattern during incoming calls.
 *
 * Channel:  com.gaurav.rakshak_connect/system_ringtone
 * Methods:  playSystemRingtone | stopSystemRingtone | setLockScreenVisibility | moveAppToBack
 */
class MainActivity : FlutterActivity() {

    private val ringtoneChannelName = "com.gaurav.rakshak_connect/system_ringtone"

    // API 28+ path
    private var ringtone: Ringtone? = null
    // API 26–27 path
    private var mediaPlayer: MediaPlayer? = null
    // Hardware vibrator
    private var vibrator: Vibrator? = null

    companion object {
        private const val MAPPLS_STATUS_CHANNEL = "com.gaurav.rakshak_connect/mappls_status"
        var mapplsInitStatus: Boolean = false
        var mapplsInitError: String? = null
        var mapplsDecryptedPackage: String? = null
        var mapplsAppId: String? = null
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        // 1. Inspect Mappls licensing configuration safely for diagnostics
        try {
            val encClass = Class.forName("com.mappls.sdk.core.utils.EncryptionUtility")
            val decMethod = encClass.getMethod("a", ByteArray::class.java)
            val olfFiles = assets.list("")?.filter { it.endsWith(".a.olf") } ?: emptyList()
            if (olfFiles.isNotEmpty()) {
                val olfBytes = assets.open(olfFiles[0]).readBytes()
                val decrypted = decMethod.invoke(null, olfBytes) as? String
                if (decrypted != null) {
                    val parts = decrypted.split("_")
                    if (parts.isNotEmpty()) mapplsAppId = parts[0]
                    if (parts.size >= 2) mapplsDecryptedPackage = parts[1]
                }
            }
        } catch (t: Throwable) {
            android.util.Log.w("MainActivity", "Mappls license inspection: ${t.message}")
        }

        // 2. Initialize Mappls SDK native context safely
        try {
            val mapplsClass = Class.forName("com.mappls.sdk.maps.Mappls")
            val getInstanceMethod = mapplsClass.getMethod("getInstance", Context::class.java)
            getInstanceMethod.invoke(null, applicationContext)
            mapplsInitStatus = true
            mapplsInitError = null
            android.util.Log.i("MainActivity", "Mappls native context successfully initialized")
        } catch (e: Throwable) {
            val realCause = e.cause ?: e
            mapplsInitStatus = false
            mapplsInitError = realCause.message ?: realCause.javaClass.simpleName
            android.util.Log.w("MainActivity", "Mappls init skipped/failed: $mapplsInitError")
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
    }

    private fun getAppSha256(): String {
        return try {
            val pm = packageManager
            val signatures = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                val pi = pm.getPackageInfo(packageName, android.content.pm.PackageManager.GET_SIGNING_CERTIFICATES)
                pi.signingInfo?.apkContentsSigners
            } else {
                @Suppress("DEPRECATION")
                val pi = pm.getPackageInfo(packageName, android.content.pm.PackageManager.GET_SIGNATURES)
                @Suppress("DEPRECATION")
                pi.signatures
            }
            if (signatures != null && signatures.isNotEmpty()) {
                val md = java.security.MessageDigest.getInstance("SHA-256")
                val digest = md.digest(signatures[0].toByteArray())
                digest.joinToString(":") { String.format("%02X", it) }
            } else ""
        } catch (_: Exception) {
            ""
        }
    }

    // ── MethodChannel ────────────────────────────────────────────────────────

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, ringtoneChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {

                    "playSystemRingtone" -> {
                        stopAllAudio()

                        val uri = RingtoneManager.getDefaultUri(RingtoneManager.TYPE_RINGTONE)
                        if (uri == null) {
                            startVibration()
                            result.success(null)
                            return@setMethodCallHandler
                        }

                        try {
                            val audioAttributes = AudioAttributes.Builder()
                                .setUsage(AudioAttributes.USAGE_NOTIFICATION_RINGTONE)
                                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                                .build()

                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                                // API 28+ (Android 9+): Ringtone API with USAGE_NOTIFICATION_RINGTONE
                                ringtone = RingtoneManager.getRingtone(applicationContext, uri)?.also {
                                    it.audioAttributes = audioAttributes
                                    it.isLooping = true
                                    it.play()
                                }
                            } else {
                                // API 26–27 (Android 8.0–8.1): MediaPlayer configured explicitly for ringtone audio
                                val player = MediaPlayer().apply {
                                    setAudioAttributes(audioAttributes)
                                    setDataSource(applicationContext, uri)
                                    isLooping = true
                                    prepare()
                                    start()
                                }
                                mediaPlayer = player
                            }

                            startVibration()
                            result.success(null)
                        } catch (e: Exception) {
                            // Non-fatal fallback: ensure vibration works even if audio initialization fails
                            startVibration()
                            result.error(
                                "RINGTONE_PLAY_ERROR",
                                "Failed to play system ringtone: ${e.message}",
                                null
                            )
                        }
                    }

                    "stopSystemRingtone" -> {
                        stopAllAudio()
                        result.success(null)
                    }

                    "setLockScreenVisibility" -> {
                        val enable = call.argument<Boolean>("enable") ?: false
                        setLockScreenMode(enable)
                        result.success(null)
                    }

                    "moveAppToBack" -> {
                        moveTaskToBack(true)
                        result.success(null)
                    }

                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, MAPPLS_STATUS_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getMapplsStatus" -> {
                        result.success(
                            mapOf(
                                "isInitialized" to mapplsInitStatus,
                                "error" to (mapplsInitError ?: "")
                            )
                        )
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.gaurav.rakshak_connect/device_performance")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getDevicePerformanceInfo" -> {
                        try {
                            val activityManager = getSystemService(Context.ACTIVITY_SERVICE) as? android.app.ActivityManager
                            val memInfo = android.app.ActivityManager.MemoryInfo()
                            activityManager?.getMemoryInfo(memInfo)
                            val totalRamMb = (memInfo.totalMem / (1024 * 1024)).toInt()
                            val isLowRam = activityManager?.isLowRamDevice ?: false
                            val cores = Runtime.getRuntime().availableProcessors()
                            val sdkInt = Build.VERSION.SDK_INT

                            result.success(
                                mapOf(
                                    "totalRamMb" to totalRamMb,
                                    "isLowRam" to isLowRam,
                                    "cores" to cores,
                                    "sdkInt" to sdkInt
                                )
                            )
                        } catch (e: Exception) {
                            result.error("PERFORMANCE_INFO_ERROR", e.message, null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.gaurav.rakshak_connect/emergency_telephony")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "sendDirectSms" -> {
                        // Emergency SMS is dispatched via native multi-recipient composer draft (`sms:` URI).
                        // Background SmsManager is disabled to ensure 100% Google Play Protect compliance.
                        result.success(mapOf("status" to "use_composer"))
                    }

                    "makeDirectCall" -> {
                        val rawNumber = call.argument<String>("phoneNumber") ?: ""
                        val cleanNumber = rawNumber.replace(Regex("[^0-9+]"), "")
                        if (cleanNumber.isEmpty()) {
                            result.success(mapOf("status" to "invalid_arguments"))
                            return@setMethodCallHandler
                        }

                        val hasCallPermission = checkSelfPermission(Manifest.permission.CALL_PHONE) == PackageManager.PERMISSION_GRANTED
                        if (hasCallPermission) {
                            try {
                                val callUri = Uri.fromParts("tel", cleanNumber, null)
                                val intent = Intent(Intent.ACTION_CALL, callUri).apply {
                                    flags = Intent.FLAG_ACTIVITY_NEW_TASK
                                }
                                startActivity(intent)
                                android.util.Log.d("MainActivity", "makeDirectCall: direct call placed to $cleanNumber")
                                result.success(mapOf("status" to "direct_dialed"))
                            } catch (e: Exception) {
                                android.util.Log.e("MainActivity", "makeDirectCall ACTION_CALL failed: ${e.message}", e)
                                val dialUri = Uri.fromParts("tel", cleanNumber, null)
                                val dialIntent = Intent(Intent.ACTION_DIAL, dialUri).apply {
                                    flags = Intent.FLAG_ACTIVITY_NEW_TASK
                                }
                                startActivity(dialIntent)
                                result.success(mapOf("status" to "dialer_opened"))
                            }
                        } else {
                            android.util.Log.w("MainActivity", "makeDirectCall: CALL_PHONE permission not granted, opening dialer")
                            val dialUri = Uri.fromParts("tel", cleanNumber, null)
                            val dialIntent = Intent(Intent.ACTION_DIAL, dialUri).apply {
                                flags = Intent.FLAG_ACTIVITY_NEW_TASK
                            }
                            startActivity(dialIntent)
                            result.success(mapOf("status" to "dialer_opened"))
                        }
                    }

                    "getDeviceDiagnostics" -> {
                        var batteryLevel = -1
                        var isCharging = false
                        try {
                            val bm = getSystemService(Context.BATTERY_SERVICE) as? BatteryManager
                            if (bm != null) {
                                batteryLevel = bm.getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY)
                                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                                    isCharging = bm.isCharging
                                }
                            }
                            if (batteryLevel == -1) {
                                val ifilter = android.content.IntentFilter(Intent.ACTION_BATTERY_CHANGED)
                                val batteryStatus = registerReceiver(null, ifilter)
                                val level = batteryStatus?.getIntExtra(BatteryManager.EXTRA_LEVEL, -1) ?: -1
                                val scale = batteryStatus?.getIntExtra(BatteryManager.EXTRA_SCALE, -1) ?: -1
                                if (level >= 0 && scale > 0) {
                                    batteryLevel = (level * 100) / scale
                                }
                                val status = batteryStatus?.getIntExtra(BatteryManager.EXTRA_STATUS, -1) ?: -1
                                isCharging = (status == BatteryManager.BATTERY_STATUS_CHARGING || status == BatteryManager.BATTERY_STATUS_FULL)
                            }
                        } catch (_: Exception) {}

                        var networkType = "none"
                        var isOnline = false
                        try {
                            val cm = getSystemService(Context.CONNECTIVITY_SERVICE) as? ConnectivityManager
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                                val activeNet = cm?.activeNetwork
                                val caps = cm?.getNetworkCapabilities(activeNet)
                                if (caps != null) {
                                    if (caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)) {
                                        isOnline = true
                                    }
                                    if (caps.hasTransport(NetworkCapabilities.TRANSPORT_WIFI)) {
                                        networkType = "wifi"
                                    } else if (caps.hasTransport(NetworkCapabilities.TRANSPORT_CELLULAR)) {
                                        networkType = "cellular"
                                    } else if (caps.hasTransport(NetworkCapabilities.TRANSPORT_ETHERNET)) {
                                        networkType = "ethernet"
                                    }
                                }
                            } else {
                                @Suppress("DEPRECATION")
                                val netInfo = cm?.activeNetworkInfo
                                @Suppress("DEPRECATION")
                                if (netInfo != null && netInfo.isConnected) {
                                    isOnline = true
                                    networkType = if (netInfo.type == ConnectivityManager.TYPE_WIFI) "wifi" else "cellular"
                                }
                            }
                        } catch (_: Exception) {}

                        result.success(mapOf(
                            "batteryLevel" to batteryLevel,
                            "isCharging" to isCharging,
                            "networkType" to networkType,
                            "isOnline" to isOnline
                        ))
                    }

                    "isBatteryOptimizationIgnored" -> {
                        try {
                            val pm = getSystemService(Context.POWER_SERVICE) as? PowerManager
                            val isIgnored = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M && pm != null) {
                                pm.isIgnoringBatteryOptimizations(packageName)
                            } else {
                                true
                            }
                            result.success(isIgnored)
                        } catch (e: Exception) {
                            result.success(true)
                        }
                    }

                    "requestIgnoreBatteryOptimizations" -> {
                        try {
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
                                val pm = getSystemService(Context.POWER_SERVICE) as? PowerManager
                                if (pm != null && !pm.isIgnoringBatteryOptimizations(packageName)) {
                                    val intent = Intent(Settings.ACTION_REQUEST_IGNORE_BATTERY_OPTIMIZATIONS).apply {
                                        data = Uri.parse("package:$packageName")
                                        flags = Intent.FLAG_ACTIVITY_NEW_TASK
                                    }
                                    startActivity(intent)
                                    result.success(true)
                                } else {
                                    result.success(true)
                                }
                            } else {
                                result.success(true)
                            }
                        } catch (e: Exception) {
                            try {
                                val fallbackIntent = Intent(Settings.ACTION_IGNORE_BATTERY_OPTIMIZATION_SETTINGS).apply {
                                    flags = Intent.FLAG_ACTIVITY_NEW_TASK
                                }
                                startActivity(fallbackIntent)
                                result.success(true)
                            } catch (_: Exception) {
                                result.success(false)
                            }
                        }
                    }

                    else -> result.notImplemented()
                }
            }
    }

    /** Dynamically toggles display over lock screen and screen turn-on. */
    private fun setLockScreenMode(enable: Boolean) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            setShowWhenLocked(enable)
            setTurnScreenOn(enable)
        } else {
            @Suppress("DEPRECATION")
            if (enable) {
                window.addFlags(
                    WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                    WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON or
                    WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
                )
            } else {
                window.clearFlags(
                    WindowManager.LayoutParams.FLAG_SHOW_WHEN_LOCKED or
                    WindowManager.LayoutParams.FLAG_TURN_SCREEN_ON or
                    WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON
                )
            }
        }
    }

    /** Starts a realistic phone ring vibration pattern (1s on, 1s off, repeat). */
    private fun startVibration() {
        stopVibration()
        try {
            vibrator = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val vibratorManager = getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager
                vibratorManager?.defaultVibrator
            } else {
                @Suppress("DEPRECATION")
                getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
            }

            val pattern = longArrayOf(0, 1000, 1000)
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val effect = VibrationEffect.createWaveform(pattern, 0)
                vibrator?.vibrate(effect)
            } else {
                @Suppress("DEPRECATION")
                vibrator?.vibrate(pattern, 0)
            }
        } catch (_: Exception) {}
    }

    private fun stopVibration() {
        try {
            vibrator?.cancel()
        } catch (_: Exception) {}
        vibrator = null
    }

    /** Stops and releases all audio and vibration resources defensively. */
    private fun stopAllAudio() {
        stopVibration()

        try { ringtone?.stop() } catch (_: Exception) {}
        ringtone = null

        try {
            mediaPlayer?.stop()
            mediaPlayer?.release()
        } catch (_: Exception) {}
        mediaPlayer = null
    }

    override fun onDestroy() {
        stopAllAudio()
        setLockScreenMode(false)
        super.onDestroy()
    }
}
