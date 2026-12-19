package com.phantom.phantom_lab

import android.Manifest
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.location.LocationManager
import android.net.ConnectivityManager
import android.net.MacAddress
import android.net.Network
import android.net.NetworkCapabilities
import android.net.NetworkRequest
import android.net.Uri
import android.net.wifi.WifiManager
import android.net.wifi.WifiNetworkSpecifier
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val channelName = "phantom/wifi"
    private val scanRequestCode = 4201

    private val handler = Handler(Looper.getMainLooper())

    private lateinit var connectivityManager: ConnectivityManager
    private lateinit var wifiManager: WifiManager

    private var pendingScanResult: MethodChannel.Result? = null
    private var scanReceiver: BroadcastReceiver? = null
    private var scanTimeout: Runnable? = null

    private var pendingConnectResult: MethodChannel.Result? = null
    private var networkCallback: ConnectivityManager.NetworkCallback? = null
    private var connectTimeout: Runnable? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        connectivityManager =
            applicationContext.getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
        wifiManager =
            applicationContext.getSystemService(Context.WIFI_SERVICE) as WifiManager
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            channelName
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "scan" -> requestScan(result)
                "isLocationEnabled" -> result.success(isLocationEnabled())
                "openLocationSettings" -> {
                    try {
                        startActivity(Intent(Settings.ACTION_LOCATION_SOURCE_SETTINGS))
                        result.success(true)
                    } catch (error: Exception) {
                        result.error(
                            "settings_failed",
                            error.message ?: "Could not open location settings.",
                            null
                        )
                    }
                }
                "openAppSettings" -> {
                    try {
                        val intent = Intent(
                            Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                            Uri.parse("package:$packageName")
                        )
                        startActivity(intent)
                        result.success(true)
                    } catch (error: Exception) {
                        result.error(
                            "settings_failed",
                            error.message ?: "Could not open app settings.",
                            null
                        )
                    }
                }
                "connect" -> {
                    val ssid = call.argument<String>("ssid")
                    val bssid = call.argument<String>("bssid")
                    val password = call.argument<String>("password")
                    if (ssid.isNullOrBlank() || password.isNullOrBlank()) {
                        result.error(
                            "bad_args",
                            "SSID and password are required.",
                            null
                        )
                    } else {
                        connectToNetwork(ssid, bssid, password, result)
                    }
                }
                "disconnect" -> {
                    disconnect()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    /* ----------------------------- Permissions ----------------------------- */

    private fun requiredPermissions(): List<String> {
        val permissions = mutableListOf(
            Manifest.permission.ACCESS_COARSE_LOCATION,
            Manifest.permission.ACCESS_FINE_LOCATION
        )
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            permissions.add(Manifest.permission.NEARBY_WIFI_DEVICES)
        }
        return permissions
    }

    private fun isDenied(permission: String): Boolean {
        return ContextCompat.checkSelfPermission(this, permission) !=
            PackageManager.PERMISSION_GRANTED
    }

    private fun isLocationEnabled(): Boolean {
        val locationManager =
            getSystemService(Context.LOCATION_SERVICE) as LocationManager
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            locationManager.isLocationEnabled
        } else {
            locationManager.isProviderEnabled(LocationManager.GPS_PROVIDER) ||
                locationManager.isProviderEnabled(LocationManager.NETWORK_PROVIDER)
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != scanRequestCode) return

        val result = pendingScanResult
        pendingScanResult = null

        if (grantResults.isNotEmpty() && grantResults.all {
                it == PackageManager.PERMISSION_GRANTED
            }
        ) {
            if (result != null) startScan(result)
        } else {
            result?.error(
                "permission_denied",
                "Location and Nearby Wi-Fi permissions are required to scan.",
                null
            )
        }
    }

    /* -------------------------------- Scanning ------------------------------ */

    private fun requestScan(result: MethodChannel.Result) {
        if (pendingScanResult != null || scanReceiver != null) {
            result.error("scan_busy", "A Wi-Fi scan is already running.", null)
            return
        }
        if (!wifiManager.isWifiEnabled) {
            result.error("wifi_disabled", "Wi-Fi is disabled.", null)
            return
        }
        if (!isLocationEnabled()) {
            result.error(
                "location_disabled",
                "Location services are turned off. Turn on location to scan Wi-Fi networks.",
                null
            )
            return
        }

        val missing = requiredPermissions().filter(::isDenied)
        if (missing.isNotEmpty()) {
            pendingScanResult = result
            ActivityCompat.requestPermissions(
                this,
                missing.toTypedArray(),
                scanRequestCode
            )
            return
        }

        startScan(result)
    }

    private fun startScan(result: MethodChannel.Result) {
        if (!isLocationEnabled()) {
            result.error(
                "location_disabled",
                "Location services are turned off. Turn on location to scan Wi-Fi networks.",
                null
            )
            return
        }
        pendingScanResult = result

        val receiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context?, intent: Intent?) {
                finishScan()
            }
        }
        scanReceiver = receiver

        try {
            ContextCompat.registerReceiver(
                this,
                receiver,
                IntentFilter(WifiManager.SCAN_RESULTS_AVAILABLE_ACTION),
                ContextCompat.RECEIVER_EXPORTED
            )
        } catch (error: Exception) {
            pendingScanResult = null
            scanReceiver = null
            result.error(
                "scan_failed",
                error.message ?: "Could not register the scan receiver.",
                null
            )
            return
        }

        val timeout = Runnable { finishScan() }
        scanTimeout = timeout
        handler.postDelayed(timeout, 9000)

        try {
            // A false return can mean scan throttling; cached results are read on
            // the broadcast or timeout fallback.
            wifiManager.startScan()
        } catch (error: SecurityException) {
            finishScanWithError(
                "permission_denied",
                "Location permission is required to scan Wi-Fi."
            )
        } catch (error: Exception) {
            finishScanWithError(
                "scan_failed",
                error.message ?: "Could not start the Wi-Fi scan."
            )
        }
    }

    private fun unregisterScanReceiver() {
        scanReceiver?.let { receiver ->
            try {
                unregisterReceiver(receiver)
            } catch (_: IllegalArgumentException) {
                // Already unregistered.
            }
        }
        scanReceiver = null
    }

    private fun clearScanTimeout() {
        scanTimeout?.let(handler::removeCallbacks)
        scanTimeout = null
    }

    private fun finishScan() {
        if (scanReceiver == null && pendingScanResult == null) return

        clearScanTimeout()
        unregisterScanReceiver()

        val result = pendingScanResult
        pendingScanResult = null
        if (result == null) return

        try {
            val networks = wifiManager.scanResults
                .filter { !it.SSID.isNullOrBlank() }
                .distinctBy { it.BSSID }
                .map { scanResult ->
                    mapOf(
                        "ssid" to scanResult.SSID,
                        "bssid" to (scanResult.BSSID ?: "").uppercase(),
                        "level" to scanResult.level,
                        "frequency" to scanResult.frequency,
                        "capabilities" to (scanResult.capabilities ?: ""),
                        "timestamp" to scanResult.timestamp
                    )
                }
            result.success(networks)
        } catch (error: SecurityException) {
            result.error(
                "permission_denied",
                "Wi-Fi scan permission was denied.",
                null
            )
        } catch (error: Exception) {
            result.error(
                "scan_failed",
                error.message ?: "Could not read scan results.",
                null
            )
        }
    }

    private fun finishScanWithError(code: String, message: String) {
        clearScanTimeout()
        unregisterScanReceiver()
        val result = pendingScanResult
        pendingScanResult = null
        result?.error(code, message, null)
    }

    /* ------------------------------ Connecting ------------------------------ */

    private fun connectToNetwork(
        ssid: String,
        bssid: String?,
        password: String,
        result: MethodChannel.Result
    ) {
        if (pendingConnectResult != null) {
            result.error(
                "connect_busy",
                "A connection is already in progress.",
                null
            )
            return
        }
        if (!wifiManager.isWifiEnabled) {
            result.error("wifi_disabled", "Wi-Fi is disabled.", null)
            return
        }
        if (requiredPermissions().any(::isDenied)) {
            result.error(
                "permission_denied",
                "Allow location and Nearby Wi-Fi permissions first.",
                null
            )
            return
        }

        // Release any previous app-scoped connection before requesting a new one.
        disconnect()
        pendingConnectResult = result

        try {
            val specifierBuilder = WifiNetworkSpecifier.Builder().setSsid(ssid)
            if (!bssid.isNullOrBlank()) {
                specifierBuilder.setBssid(
                    MacAddress.fromString(bssid.trim().lowercase())
                )
            }
            specifierBuilder.setWpa2Passphrase(password)

            val request = NetworkRequest.Builder()
                .addTransportType(NetworkCapabilities.TRANSPORT_WIFI)
                .removeCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET)
                .setNetworkSpecifier(specifierBuilder.build())
                .build()

            val callback = object : ConnectivityManager.NetworkCallback() {
                override fun onAvailable(network: Network) {
                    handler.post { finishConnect(true, null) }
                }

                override fun onUnavailable() {
                    handler.post {
                        finishConnect(
                            false,
                            "The router rejected the password, was not found, or the prompt was cancelled."
                        )
                    }
                }

                override fun onLost(network: Network) {
                    handler.post {
                        if (pendingConnectResult == null) {
                            networkCallback = null
                        }
                    }
                }
            }

            networkCallback = callback
            connectivityManager.requestNetwork(request, callback)

            val timeout = Runnable {
                finishConnect(
                    false,
                    "Connection timed out before Android could join the router."
                )
            }
            connectTimeout = timeout
            handler.postDelayed(timeout, 30000)
        } catch (error: Exception) {
            finishConnect(
                false,
                error.message ?: "Could not start the connection."
            )
        }
    }

    private fun finishConnect(success: Boolean, message: String?) {
        connectTimeout?.let(handler::removeCallbacks)
        connectTimeout = null

        val result = pendingConnectResult
        pendingConnectResult = null

        if (success) {
            result?.success(mapOf("connected" to true))
            return
        }

        networkCallback?.let { callback ->
            try {
                connectivityManager.unregisterNetworkCallback(callback)
            } catch (_: Exception) {
                // Callback already released.
            }
        }
        networkCallback = null

        result?.success(
            mapOf(
                "connected" to false,
                "message" to (message ?: "Could not connect to the router.")
            )
        )
    }

    private fun disconnect() {
        connectTimeout?.let(handler::removeCallbacks)
        connectTimeout = null

        networkCallback?.let { callback ->
            try {
                connectivityManager.unregisterNetworkCallback(callback)
            } catch (_: Exception) {
                // Callback already released.
            }
        }
        networkCallback = null

        val result = pendingConnectResult
        pendingConnectResult = null
        result?.success(
            mapOf(
                "connected" to false,
                "message" to "The connection attempt was cancelled."
            )
        )
    }

    override fun onDestroy() {
        clearScanTimeout()
        unregisterScanReceiver()
        connectTimeout?.let(handler::removeCallbacks)
        connectTimeout = null

        networkCallback?.let { callback ->
            try {
                connectivityManager.unregisterNetworkCallback(callback)
            } catch (_: Exception) {
                // Callback already released.
            }
        }
        networkCallback = null

        pendingScanResult?.error("activity_closed", "Activity closed.", null)
        pendingConnectResult?.success(
            mapOf(
                "connected" to false,
                "message" to "Activity closed."
            )
        )
        pendingScanResult = null
        pendingConnectResult = null

        super.onDestroy()
    }
}
