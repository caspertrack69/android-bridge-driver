package com.example.bridge

import android.annotation.SuppressLint
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothDevice
import android.bluetooth.BluetoothSocket
import java.io.IOException
import java.util.UUID
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit
import java.util.concurrent.TimeoutException

class NativeBridgeException(
    val code: String,
    override val message: String,
) : Exception(message)

class BluetoothPrinterManager {
    private val sppUuid: UUID = UUID.fromString("00001101-0000-1000-8000-00805F9B34FB")
    private val connectTimeoutMs = 8000L
    private val writeTimeoutMs = 15000L
    private var socket: BluetoothSocket? = null
    private var connectedDevice: BluetoothDevice? = null

    @SuppressLint("MissingPermission")
    fun listPairedPrinters(): List<Map<String, Any?>> {
        val adapter = bluetoothAdapter()
        ensureBluetoothEnabled(adapter)

        return adapter.bondedDevices
            .sortedBy { it.name ?: it.address }
            .map { device ->
                mapOf(
                    "name" to (device.name ?: "Bluetooth Printer"),
                    "address" to device.address,
                    "type" to "bluetooth_classic",
                    "paired" to true,
                    "selected" to false,
                    "connected" to (connectedDevice?.address == device.address && isConnected()),
                )
            }
    }

    @SuppressLint("MissingPermission")
    fun connect(address: String): Map<String, Any?> {
        val adapter = bluetoothAdapter()
        ensureBluetoothEnabled(adapter)

        val device = try {
            adapter.getRemoteDevice(address)
        } catch (error: IllegalArgumentException) {
            throw NativeBridgeException("UNSUPPORTED_PRINTER", "Address printer tidak valid.")
        }

        disconnect()
        adapter.cancelDiscovery()

        val candidate = try {
            device.createRfcommSocketToServiceRecord(sppUuid)
        } catch (error: IOException) {
            throw NativeBridgeException(
                "PRINTER_DISCONNECTED",
                error.message ?: "Socket printer tidak bisa dibuat.",
            )
        }

        val executor = Executors.newSingleThreadExecutor()
        try {
            val future = executor.submit<Boolean> {
                candidate.connect()
                true
            }
            future.get(connectTimeoutMs, TimeUnit.MILLISECONDS)
            socket = candidate
            connectedDevice = device
            return connectedPrinter()
                ?: throw NativeBridgeException("PRINTER_DISCONNECTED", "Printer tidak terhubung.")
        } catch (error: TimeoutException) {
            closeQuietly(candidate)
            throw NativeBridgeException(
                "PRINTER_CONNECT_TIMEOUT",
                "Koneksi printer melewati batas waktu.",
            )
        } catch (error: Exception) {
            closeQuietly(candidate)
            throw NativeBridgeException(
                "PRINTER_DISCONNECTED",
                error.cause?.message ?: error.message ?: "Printer tidak bisa dihubungkan.",
            )
        } finally {
            executor.shutdownNow()
        }
    }

    fun disconnect() {
        socket?.let { closeQuietly(it) }
        socket = null
        connectedDevice = null
    }

    fun isConnected(): Boolean {
        return socket?.isConnected == true
    }

    @SuppressLint("MissingPermission")
    fun connectedPrinter(): Map<String, Any?>? {
        val device = connectedDevice ?: return null
        return mapOf(
            "name" to (device.name ?: "Bluetooth Printer"),
            "address" to device.address,
            "type" to "bluetooth_classic",
            "paired" to true,
            "selected" to true,
            "connected" to isConnected(),
        )
    }

    fun write(bytes: ByteArray) {
        val activeSocket = socket
        if (activeSocket == null || !activeSocket.isConnected) {
            throw NativeBridgeException(
                "PRINTER_DISCONNECTED",
                "Printer tidak terhubung.",
            )
        }

        val executor = Executors.newSingleThreadExecutor()
        try {
            val future = executor.submit<Boolean> {
                activeSocket.outputStream.write(bytes)
                activeSocket.outputStream.flush()
                true
            }
            future.get(writeTimeoutMs, TimeUnit.MILLISECONDS)
        } catch (error: TimeoutException) {
            disconnect()
            throw NativeBridgeException("PRINT_TIMEOUT", "Printer tidak merespons.")
        } catch (error: Exception) {
            disconnect()
            throw NativeBridgeException(
                "PRINT_FAILED",
                error.cause?.message ?: error.message ?: "Raw print gagal dikirim.",
            )
        } finally {
            executor.shutdownNow()
        }
    }

    private fun bluetoothAdapter(): BluetoothAdapter {
        return BluetoothAdapter.getDefaultAdapter()
            ?: throw NativeBridgeException(
                "UNSUPPORTED_PRINTER",
                "Perangkat Android tidak memiliki Bluetooth adapter.",
            )
    }

    private fun ensureBluetoothEnabled(adapter: BluetoothAdapter) {
        if (!adapter.isEnabled) {
            throw NativeBridgeException(
                "PRINTER_DISCONNECTED",
                "Bluetooth Android belum aktif.",
            )
        }
    }

    private fun closeQuietly(socket: BluetoothSocket) {
        try {
            socket.close()
        } catch (_: IOException) {
            // Closing an already-broken socket should not hide the original failure.
        }
    }
}
