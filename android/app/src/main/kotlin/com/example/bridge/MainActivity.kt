package com.example.bridge

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val channelName = "android_bridge_driver/platform"
    private val permissionRequestCode = 9210
    private lateinit var printerManager: BluetoothPrinterManager
    private var pendingPermissionResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        printerManager = BluetoothPrinterManager()

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName).setMethodCallHandler {
            call,
            result ->
            when (call.method) {
                "getAppDataDirectory" -> result.success(filesDir.absolutePath)
                "requestBluetoothPermissions" -> requestBluetoothPermissions(result)
                "listPairedPrinters" -> withBluetoothPermission(result) {
                    result.success(printerManager.listPairedPrinters())
                }
                "connectPrinter" -> withBluetoothPermission(result) {
                    val address = call.argument<String>("address")
                    if (address.isNullOrBlank()) {
                        result.error("INVALID_PAYLOAD", "Address printer wajib diisi.", null)
                    } else {
                        runOffUi(result) { printerManager.connect(address) }
                    }
                }
                "disconnectPrinter" -> {
                    runOffUi(result) {
                        printerManager.disconnect()
                        true
                    }
                }
                "isPrinterConnected" -> result.success(printerManager.isConnected())
                "connectedPrinter" -> result.success(printerManager.connectedPrinter())
                "writePrinterBytes" -> withBluetoothPermission(result) {
                    val bytes = call.arguments as? ByteArray
                    if (bytes == null) {
                        result.error("INVALID_PAYLOAD", "Bytes printer tidak valid.", null)
                    } else {
                        runOffUi(result) {
                            printerManager.write(bytes)
                            true
                        }
                    }
                }
                "startForegroundService" -> {
                    startBridgeForegroundService()
                    result.success(true)
                }
                "stopForegroundService" -> {
                    stopService(Intent(this, BridgeForegroundService::class.java))
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != permissionRequestCode) {
            return
        }

        val granted = requiredBluetoothPermissions().all { permission ->
            checkSelfPermissionCompat(permission) == PackageManager.PERMISSION_GRANTED
        }
        pendingPermissionResult?.success(granted)
        pendingPermissionResult = null
    }

    private fun requestBluetoothPermissions(result: MethodChannel.Result) {
        if (hasBluetoothPermissions()) {
            result.success(true)
            return
        }

        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.M) {
            result.success(true)
            return
        }

        if (pendingPermissionResult != null) {
            result.error("PERMISSION_REQUIRED", "Request permission sedang berjalan.", null)
            return
        }

        pendingPermissionResult = result
        requestPermissions(requiredBluetoothPermissions(), permissionRequestCode)
    }

    private fun withBluetoothPermission(
        result: MethodChannel.Result,
        action: () -> Unit,
    ) {
        if (!hasBluetoothPermissions()) {
            result.error(
                "PERMISSION_REQUIRED",
                "Permission Bluetooth belum diberikan.",
                null,
            )
            return
        }

        action()
    }

    private fun hasBluetoothPermissions(): Boolean {
        return requiredBluetoothPermissions().all { permission ->
            checkSelfPermissionCompat(permission) == PackageManager.PERMISSION_GRANTED
        }
    }

    private fun requiredBluetoothPermissions(): Array<String> {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            arrayOf(
                Manifest.permission.BLUETOOTH_CONNECT,
                Manifest.permission.BLUETOOTH_SCAN,
            )
        } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            arrayOf(Manifest.permission.ACCESS_FINE_LOCATION)
        } else {
            emptyArray()
        }
    }

    private fun checkSelfPermissionCompat(permission: String): Int {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            checkSelfPermission(permission)
        } else {
            PackageManager.PERMISSION_GRANTED
        }
    }

    private fun startBridgeForegroundService() {
        val intent = Intent(this, BridgeForegroundService::class.java)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            startForegroundService(intent)
        } else {
            startService(intent)
        }
    }

    private fun <T> runOffUi(
        result: MethodChannel.Result,
        action: () -> T,
    ) {
        Thread {
            try {
                val value = action()
                runOnUiThread { result.success(value) }
            } catch (error: NativeBridgeException) {
                runOnUiThread { result.error(error.code, error.message, null) }
            } catch (error: SecurityException) {
                runOnUiThread {
                    result.error(
                        "PERMISSION_REQUIRED",
                        error.message ?: "Permission Bluetooth belum diberikan.",
                        null,
                    )
                }
            } catch (error: Throwable) {
                runOnUiThread {
                    result.error(
                        "PRINT_FAILED",
                        error.message ?: "Operasi printer gagal.",
                        null,
                    )
                }
            }
        }.start()
    }
}
