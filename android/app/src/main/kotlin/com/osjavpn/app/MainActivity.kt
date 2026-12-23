package com.osjavpn.app

import android.app.Activity
import android.content.Intent
import android.net.VpnService
import com.wireguard.android.backend.BackendException
import com.wireguard.android.backend.GoBackend
import com.wireguard.android.backend.Tunnel
import com.wireguard.config.Config
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayInputStream
import java.nio.charset.StandardCharsets
import java.util.Locale
import java.util.concurrent.TimeUnit
import kotlin.concurrent.thread

class MainActivity : FlutterActivity() {
    private val channelName = "osja_vpn/control"
    private val vpnPermissionRequestCode = 2401

    private val backend: GoBackend by lazy { GoBackend(applicationContext) }

    @Volatile
    private var activeTunnel: SimpleTunnel? = null

    @Volatile
    private var workerRunning = false

    private var pendingResult: MethodChannel.Result? = null
    private var pendingConfig: Config? = null
    private var pendingTunnel: SimpleTunnel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getStatus" -> {
                        try {
                            result.success(statusMap())
                        } catch (e: Exception) {
                            result.error("STATUS_ERROR", e.message, null)
                        }
                    }

                    "connect" -> {
                        val wgConfig = call.argument<String>("config")?.trim()
                        val requestedName = call.argument<String>("name") ?: "osjavpn"
                        if (wgConfig.isNullOrEmpty()) {
                            result.error("INVALID_CONFIG", "WireGuard config គ្មានមាតិកា។", null)
                            return@setMethodCallHandler
                        }
                        if (workerRunning || pendingResult != null) {
                            result.error("VPN_BUSY", "កំពុងដំណើរការតភ្ជាប់រួចរាល់ហើយ។", null)
                            return@setMethodCallHandler
                        }

                        val tunnel = SimpleTunnel(sanitizeTunnelName(requestedName))
                        val parsed: Config = try {
                            Config.parse(
                                ByteArrayInputStream(wgConfig.toByteArray(StandardCharsets.UTF_8))
                            )
                        } catch (e: Exception) {
                            result.error("INVALID_CONFIG", e.message ?: e.toString(), null)
                            return@setMethodCallHandler
                        }

                        val prepareIntent = VpnService.prepare(applicationContext)
                        if (prepareIntent != null) {
                            pendingResult = result
                            pendingConfig = parsed
                            pendingTunnel = tunnel
                            try {
                                @Suppress("DEPRECATION")
                                startActivityForResult(prepareIntent, vpnPermissionRequestCode)
                            } catch (e: Exception) {
                                clearPendingPermission()
                                result.error("VPN_PERMISSION_ERROR", e.message, null)
                            }
                        } else {
                            bringTunnelUp(tunnel, parsed, result)
                        }
                    }

                    "disconnect" -> {
                        if (workerRunning) {
                            result.error("VPN_BUSY", "កំពុងដំណើរការ...", null)
                            return@setMethodCallHandler
                        }
                        workerRunning = true
                        thread(name = "osja-vpn-stop") {
                            try {
                                val tunnel = activeTunnel ?: SimpleTunnel("osjavpn")
                                backend.setState(tunnel, Tunnel.State.DOWN, null)
                                activeTunnel = null
                                val map = statusMap()
                                runOnUiThread { result.success(map) }
                            } catch (e: Exception) {
                                runOnUiThread {
                                    result.error("DISCONNECT_FAILED", e.message ?: e.toString(), null)
                                }
                            } finally {
                                workerRunning = false
                            }
                        }
                    }

                    "pingHost" -> {
                        val host = call.argument<String>("host") ?: ""
                        thread(name = "osja-ping") {
                            val latency = nativePing(host)
                            runOnUiThread { result.success(latency) }
                        }
                    }

                    "backendVersion" -> {
                        thread {
                            val version = try {
                                backend.version
                            } catch (_: Exception) {
                                "wireguard-go"
                            }
                            runOnUiThread { result.success(version) }
                        }
                    }

                    else -> result.notImplemented()
                }
            }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)

        if (requestCode != vpnPermissionRequestCode) return

        val result = pendingResult
        val config = pendingConfig
        val tunnel = pendingTunnel
        clearPendingPermission()

        if (result == null) return

        if (resultCode == Activity.RESULT_OK && config != null && tunnel != null) {
            bringTunnelUp(tunnel, config, result)
        } else {
            result.error(
                "VPN_PERMISSION_DENIED",
                "សិទ្ធិ VPN ត្រូវបានបដិសេធ / VPN permission was denied.",
                null
            )
        }
    }

    private fun clearPendingPermission() {
        pendingResult = null
        pendingConfig = null
        pendingTunnel = null
    }

    private fun bringTunnelUp(tunnel: SimpleTunnel, config: Config, result: MethodChannel.Result) {
        workerRunning = true
        thread(name = "osja-vpn-start") {
            try {
                activeTunnel?.let { old ->
                    if (old.name != tunnel.name) {
                        try {
                            backend.setState(old, Tunnel.State.DOWN, null)
                        } catch (_: Exception) {
                        }
                    }
                }
                val state = backend.setState(tunnel, Tunnel.State.UP, config)
                if (state == Tunnel.State.UP) {
                    activeTunnel = tunnel
                    val map = statusMap()
                    runOnUiThread { result.success(map) }
                } else {
                    runOnUiThread {
                        result.error("CONNECT_FAILED", "VPN state: ${state.name}", null)
                    }
                }
            } catch (e: BackendException) {
                val detail = e.message ?: e.toString()
                runOnUiThread {
                    result.error("CONNECT_FAILED", localizeBackendError(detail), detail)
                }
            } catch (e: Exception) {
                runOnUiThread {
                    result.error("CONNECT_FAILED", e.message ?: e.toString(), null)
                }
            } finally {
                workerRunning = false
            }
        }
    }

    private fun localizeBackendError(message: String): String {
        return when {
            message.contains("VPN_NOT_AUTHORIZED", ignoreCase = true) ->
                "សិទ្ធិ VPN មិនទាន់បានអនុញ្ញាតទេ។"
            message.contains("DNS", ignoreCase = true) ->
                "មិនអាចរកអាសយដ្ឋាន Server (DNS resolution បរាជ័យ): $message"
            message.contains("CONFIG", ignoreCase = true) ->
                "Config WireGuard មិនត្រឹមត្រូវ: $message"
            else -> message
        }
    }

    private fun statusMap(): Map<String, Any?> {
        val tunnel = activeTunnel
        val isUp = tunnel != null && backend.getState(tunnel) == Tunnel.State.UP
        if (!isUp) {
            return mapOf(
                "state" to "disconnected",
                "name" to "",
                "rxBytes" to 0L,
                "txBytes" to 0L,
                "lastHandshake" to 0L
            )
        }
        val stats = try {
            backend.getStatistics(tunnel)
        } catch (_: Exception) {
            null
        }
        var lastHandshake = 0L
        if (stats != null) {
            for (key in stats.peers()) {
                val peerStats = stats.peer(key)
                if (peerStats != null && peerStats.latestHandshakeEpochMillis() > lastHandshake) {
                    lastHandshake = peerStats.latestHandshakeEpochMillis()
                }
            }
        }
        return mapOf(
            "state" to "connected",
            "name" to tunnel.name,
            "rxBytes" to (stats?.totalRx() ?: 0L),
            "txBytes" to (stats?.totalTx() ?: 0L),
            "lastHandshake" to lastHandshake
        )
    }

    private fun nativePing(host: String): Int? {
        if (host.isBlank() || !host.matches(Regex("[a-zA-Z0-9.:-]+"))) return null
        return try {
            val process = ProcessBuilder("/system/bin/ping", "-c", "1", "-W", "2", host)
                .redirectErrorStream(true)
                .start()
            val finished = process.waitFor(3, TimeUnit.SECONDS)
            if (!finished) {
                process.destroyForcibly()
                return null
            }
            val output = process.inputStream.bufferedReader().readText()
            val regex = Regex("time[=<]\\s*([0-9.]+)")
            val match = regex.find(output)
            match?.groupValues?.get(1)?.toDoubleOrNull()?.toInt()?.let { if (it <= 0) 1 else it }
        } catch (_: Exception) {
            null
        }
    }

    private fun sanitizeTunnelName(raw: String): String {
        val cleaned = raw.lowercase(Locale.ROOT).replace(Regex("[^a-z0-9_=+.-]"), "")
        val base = if (cleaned.isEmpty()) "osjavpn" else cleaned
        return base.take(Tunnel.NAME_MAX_LENGTH).ifEmpty { "osjavpn" }
    }

    override fun onDestroy() {
        pendingResult?.error("ACTIVITY_DESTROYED", "Activity destroyed during permission request", null)
        clearPendingPermission()
        super.onDestroy()
    }

    private class SimpleTunnel(private val tunnelName: String) : Tunnel {
        override fun getName(): String = tunnelName
        override fun onStateChange(newState: Tunnel.State) {}
    }
}
