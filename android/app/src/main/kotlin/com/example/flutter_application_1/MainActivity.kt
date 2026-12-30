package com.example.flutter_application_1

import android.app.Activity
import android.net.nsd.NsdManager
import android.net.nsd.NsdServiceInfo
import android.os.Handler
import android.os.Looper
import android.app.KeyguardManager
import android.content.Intent
import android.os.Build
import android.util.Base64
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors
import javax.crypto.SecretKeyFactory
import javax.crypto.spec.PBEKeySpec

class MainActivity : FlutterActivity() {
    private val worker = Executors.newSingleThreadExecutor()
    private var pendingOwner: MethodChannel.Result? = null
    private val ownerRequest = 0x4650

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "foodpoint/local")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "findKitchen" -> findKitchen(result)
                    "owner" -> confirmOwner(result)
                    "derive" -> {
                        val password = call.argument<String>("password")
                        val salt = call.argument<String>("salt")
                        if (password == null || salt == null || Build.VERSION.SDK_INT < 26) {
                            result.error("unavailable", "Password check unavailable", null)
                        } else {
                            worker.execute {
                                val spec = PBEKeySpec(
                                    password.toCharArray(), salt.toByteArray(Charsets.UTF_8),
                                    600000, 256
                                )
                                try {
                                    val bytes = SecretKeyFactory.getInstance("PBKDF2WithHmacSHA256")
                                        .generateSecret(spec).encoded
                                    val value = Base64.encodeToString(bytes, Base64.NO_WRAP)
                                    bytes.fill(0)
                                    runOnUiThread { result.success(value) }
                                } catch (_: Exception) {
                                    runOnUiThread { result.error("derive", "Password check failed", null) }
                                } finally {
                                    spec.clearPassword()
                                }
                            }
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    @Suppress("DEPRECATION")
    private fun findKitchen(result: MethodChannel.Result) {
        val nsd = getSystemService(NsdManager::class.java)
        val ui = Handler(Looper.getMainLooper())
        var done = false
        lateinit var listener: NsdManager.DiscoveryListener
        fun finish(ip: String?) {
            ui.post {
                if (!done) {
                    done = true
                    runCatching { nsd.stopServiceDiscovery(listener) }
                    result.success(ip)
                }
            }
        }
        listener = object : NsdManager.DiscoveryListener {
            override fun onDiscoveryStarted(type: String) {}
            override fun onDiscoveryStopped(type: String) {}
            override fun onStartDiscoveryFailed(type: String, code: Int) = finish(null)
            override fun onStopDiscoveryFailed(type: String, code: Int) {}
            override fun onServiceLost(info: NsdServiceInfo) {}
            override fun onServiceFound(info: NsdServiceInfo) {
                runCatching {
                    nsd.resolveService(info, object : NsdManager.ResolveListener {
                        override fun onResolveFailed(info: NsdServiceInfo, code: Int) {}
                        override fun onServiceResolved(info: NsdServiceInfo) {
                            if (info.port != 8792) return
                            val address = if (Build.VERSION.SDK_INT >= 34)
                                info.hostAddresses.firstOrNull { it is java.net.Inet4Address }
                            else info.host
                            if (address is java.net.Inet4Address) finish(address.hostAddress)
                        }
                    })
                }
            }
        }
        ui.postDelayed({ finish(null) }, 4000)
        runCatching { nsd.discoverServices("_foodpoint._tcp.", NsdManager.PROTOCOL_DNS_SD, listener) }
            .onFailure { finish(null) }
    }

    @Suppress("DEPRECATION")
    private fun confirmOwner(result: MethodChannel.Result) {
        if (pendingOwner != null) {
            result.success(false)
            return
        }
        val manager = getSystemService(KeyguardManager::class.java)
        val intent = manager.createConfirmDeviceCredentialIntent(
            "FoodPoint", "Подтвердите настройку профиля на этом устройстве"
        )
        if (intent == null) {
            result.error("no-screen-lock", "Set up device screen lock", null)
            return
        }
        pendingOwner = result
        try {
            startActivityForResult(intent, ownerRequest)
        } catch (_: Exception) {
            pendingOwner = null
            result.success(false)
        }
    }

    @Deprecated("Activity result forwarded by FlutterActivity")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode == ownerRequest && pendingOwner != null) {
            val pending = pendingOwner
            pendingOwner = null
            pending?.success(resultCode == Activity.RESULT_OK)
        } else {
            super.onActivityResult(requestCode, resultCode, data)
        }
    }

    override fun onDestroy() {
        pendingOwner?.success(false)
        pendingOwner = null
        worker.shutdown()
        super.onDestroy()
    }
}
