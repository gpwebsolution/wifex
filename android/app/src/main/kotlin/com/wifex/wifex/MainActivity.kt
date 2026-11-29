package com.wifex.wifex

import android.Manifest
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.location.LocationManager
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.net.wifi.ScanResult
import android.net.wifi.WifiManager
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.net.Inet4Address
import java.net.InetAddress
import java.net.NetworkInterface
import java.util.Locale
import java.util.concurrent.CountDownLatch
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit
import kotlin.math.abs

class MainActivity : FlutterActivity() {
    private val methodChannelName = "com.wifex/native"
    private val eventChannelName = "com.wifex/wifi_stream"
    private val executor = Executors.newCachedThreadPool()
    private val mainHandler = Handler(Looper.getMainLooper())
    private var eventSink: EventChannel.EventSink? = null
    private var monitorRunnable: Runnable? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            methodChannelName,
        ).setMethodCallHandler { call, result -> handleMethod(call, result) }

        EventChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            eventChannelName,
        ).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    eventSink = events
                    startMonitor()
                }

                override fun onCancel(arguments: Any?) {
                    stopMonitor()
                    eventSink = null
                }
            },
        )
    }

    override fun onDestroy() {
        stopMonitor()
        executor.shutdownNow()
        super.onDestroy()
    }

    private fun handleMethod(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "getConnectionInfo" -> result.success(connectionInfo())
            "getCapabilities" -> result.success(capabilities())
            "getNetworkInterface" -> result.success(networkInterfaceInfo())
            "getArpTable" -> runAsync(result) { arpTable() }
            "scanWifi" -> {
                val force = call.argument<Boolean>("forceRefresh") ?: true
                runAsync(result) { scanWifi(force) }
            }
            "ping" -> {
                val host = call.argument<String>("host") ?: ""
                val count = (call.argument<Int>("count") ?: 4).coerceIn(1, 30)
                val timeout = (call.argument<Int>("timeoutSeconds") ?: 4).coerceIn(1, 30)
                runAsync(result) { ping(host, count, timeout) }
            }
            "traceroute" -> {
                val host = call.argument<String>("host") ?: ""
                val maxHops = (call.argument<Int>("maxHops") ?: 20).coerceIn(1, 30)
                val timeout = (call.argument<Int>("timeoutSeconds") ?: 1).coerceIn(1, 10)
                runAsync(result) { traceroute(host, maxHops, timeout) }
            }
            "openWifiSettings" -> openWifiSettings(result)
            else -> result.notImplemented()
        }
    }

    private fun runAsync(result: MethodChannel.Result, block: () -> Any?) {
        executor.execute {
            try {
                val value = block()
                mainHandler.post { result.success(value) }
            } catch (error: Exception) {
                mainHandler.post {
                    result.error(
                        "native_error",
                        error.message ?: "Falha ao executar operação nativa.",
                        null,
                    )
                }
            }
        }
    }

    private fun openWifiSettings(result: MethodChannel.Result) {
        try {
            val intent = Intent(Settings.ACTION_WIFI_SETTINGS)
            intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
            startActivity(intent)
            result.success(null)
        } catch (error: Exception) {
            result.error("open_settings_failed", error.message, null)
        }
    }

    private fun hasPermission(permission: String): Boolean =
        checkSelfPermission(permission) == PackageManager.PERMISSION_GRANTED

    private fun locationEnabled(): Boolean {
        return try {
            val manager = getSystemService(Context.LOCATION_SERVICE) as LocationManager
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                manager.isLocationEnabled
            } else {
                @Suppress("DEPRECATION")
                manager.isProviderEnabled(LocationManager.GPS_PROVIDER) ||
                    manager.isProviderEnabled(LocationManager.NETWORK_PROVIDER)
            }
        } catch (_: Exception) {
            false
        }
    }

    private fun wifiManager(): WifiManager =
        applicationContext.getSystemService(Context.WIFI_SERVICE) as WifiManager

    private fun connectionInfo(): Map<String, Any?> {
        val connectivity =
            getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
        val active = connectivity.activeNetwork
        val caps = active?.let { connectivity.getNetworkCapabilities(it) }
        val link = active?.let { connectivity.getLinkProperties(it) }

        val isWifi = caps?.hasTransport(NetworkCapabilities.TRANSPORT_WIFI) == true
        val isVpn = caps?.hasTransport(NetworkCapabilities.TRANSPORT_VPN) == true
        val isMetered = try {
            connectivity.isActiveNetworkMetered
        } catch (_: Exception) {
            false
        }

        var ssid = ""
        var bssid = ""
        var rssi: Int? = null
        var frequency: Int? = null
        var linkSpeed: Int? = null
        var wifiEnabled = false
        try {
            val manager = wifiManager()
            wifiEnabled = manager.isWifiEnabled
            @Suppress("DEPRECATION")
            val info = manager.connectionInfo
            if (info != null) {
                val rawSsid = info.ssid?.trim('"') ?: ""
                ssid = if (rawSsid.startsWith("<")) "" else rawSsid
                val rawBssid = info.bssid ?: ""
                bssid = if (rawBssid == "02:00:00:00:00:00") "" else rawBssid
                if (info.rssi in -126..-1) rssi = info.rssi
                if (info.frequency > 0) frequency = info.frequency
                if (info.linkSpeed > 0) linkSpeed = info.linkSpeed
            }
        } catch (_: Exception) {
            // Permissões negadas: mantém apenas o que o Android expõe.
        }

        val ipv4 = link?.linkAddresses?.firstOrNull {
            it.address is Inet4Address && !it.address.isLoopbackAddress
        }
        val gateway = link?.routes?.firstOrNull { it.isDefaultRoute }?.gateway?.hostAddress
        val dns = link?.dnsServers?.mapNotNull { it.hostAddress } ?: emptyList()

        return mapOf(
            "ssid" to ssid,
            "bssid" to bssid,
            "ipAddress" to ipv4?.address?.hostAddress,
            "gateway" to gateway,
            "dnsServers" to dns,
            "linkSpeedMbps" to linkSpeed,
            "rssi" to rssi,
            "frequency" to frequency,
            "interfaceName" to link?.interfaceName,
            "prefixLength" to ipv4?.prefixLength,
            "isWifi" to isWifi,
            "isConnected" to (active != null),
            "isVpn" to isVpn,
            "isMetered" to isMetered,
            "wifiEnabled" to wifiEnabled,
            "locationEnabled" to locationEnabled(),
            "publicIp" to null,
        )
    }

    private fun capabilities(): Map<String, Any?> {
        val wifiEnabled = try {
            wifiManager().isWifiEnabled
        } catch (_: Exception) {
            false
        }
        return mapOf(
            "sdkInt" to Build.VERSION.SDK_INT,
            "locationEnabled" to locationEnabled(),
            "wifiEnabled" to wifiEnabled,
            "manufacturer" to Build.MANUFACTURER,
            "model" to Build.MODEL,
            "release" to Build.VERSION.RELEASE,
        )
    }

    private fun networkInterfaceInfo(): Map<String, Any?> {
        val base = connectionInfo()
        val ip = base["ipAddress"] as String?
        var mac: String? = null
        try {
            if (ip != null) {
                val network = NetworkInterface.getByInetAddress(InetAddress.getByName(ip))
                val hardware = network?.hardwareAddress
                if (hardware != null && hardware.isNotEmpty()) {
                    mac = hardware.joinToString(":") {
                        String.format(Locale.US, "%02X", it)
                    }
                }
            }
        } catch (_: Exception) {
            mac = null
        }
        if (mac == null) {
            try {
                @Suppress("DEPRECATION")
                val reported = wifiManager().connectionInfo?.macAddress
                if (!reported.isNullOrBlank() && reported != "02:00:00:00:00:00") {
                    mac = reported
                }
            } catch (_: Exception) {
                mac = null
            }
        }
        return mapOf(
            "interfaceName" to base["interfaceName"],
            "ipAddress" to base["ipAddress"],
            "prefixLength" to base["prefixLength"],
            "gateway" to base["gateway"],
            "dnsServers" to base["dnsServers"],
            "macAddress" to mac,
            "isWifi" to base["isWifi"],
        )
    }

    private fun scanWifi(forceRefresh: Boolean): Map<String, Any?> {
        val manager = wifiManager()
        if (!manager.isWifiEnabled) {
            return scanError("Wi-Fi desligado. Ative o Wi-Fi para varrer redes.")
        }

        val locationGranted =
            hasPermission(Manifest.permission.ACCESS_FINE_LOCATION)
        val nearbyGranted = Build.VERSION.SDK_INT < 33 ||
            hasPermission("android.permission.NEARBY_WIFI_DEVICES")
        if (!locationGranted && !nearbyGranted) {
            return scanError(
                "Permissão de localização/dispositivos próximos não concedida.",
            )
        }

        var scanStarted = false
        var fromCache = true
        var receiverError: String? = null

        if (forceRefresh) {
            val latch = CountDownLatch(1)
            val receiver = object : BroadcastReceiver() {
                override fun onReceive(context: Context?, intent: Intent?) {
                    latch.countDown()
                }
            }
            val filter = IntentFilter(WifiManager.SCAN_RESULTS_AVAILABLE_ACTION)
            try {
                if (Build.VERSION.SDK_INT >= 33) {
                    applicationContext.registerReceiver(
                        receiver,
                        filter,
                        Context.RECEIVER_NOT_EXPORTED,
                    )
                } else {
                    @Suppress("DEPRECATION")
                    applicationContext.registerReceiver(receiver, filter)
                }
                scanStarted = manager.startScan()
                if (scanStarted) {
                    fromCache = false
                    latch.await(6, TimeUnit.SECONDS)
                }
            } catch (error: SecurityException) {
                receiverError = "Permissão Wi-Fi negada pelo Android."
            } catch (error: Exception) {
                receiverError = error.message
            } finally {
                try {
                    applicationContext.unregisterReceiver(receiver)
                } catch (_: Exception) {
                    // Receptor já removido.
                }
            }
        }

        val results = try {
            manager.scanResults
        } catch (_: Exception) {
            emptyList<ScanResult>()
        }

        val networks = results.map { result ->
            mapOf(
                "ssid" to (result.SSID ?: ""),
                "bssid" to (result.BSSID ?: ""),
                "rssi" to result.level,
                "frequency" to result.frequency,
                "channelWidth" to channelWidth(result),
                "centerFreq0" to result.centerFreq0,
                "centerFreq1" to result.centerFreq1,
                "capabilities" to (result.capabilities ?: ""),
                "wifiStandard" to wifiStandardName(result),
                "timestampMicros" to result.timestamp,
                "isPasspoint" to result.isPasspointNetwork,
            )
        }

        return mapOf(
            "networks" to networks,
            "scanStarted" to scanStarted,
            "fromCache" to (fromCache || !scanStarted),
            "error" to receiverError,
        )
    }

    private fun scanError(message: String): Map<String, Any?> = mapOf(
        "networks" to emptyList<Map<String, Any?>>(),
        "scanStarted" to false,
        "fromCache" to true,
        "error" to message,
    )

    private fun channelWidth(result: ScanResult): Int {
        val center0 = result.centerFreq0
        if (center0 <= 0) return 20
        if (result.centerFreq1 > 0) return 80
        val diff = abs(center0 - result.frequency)
        return when {
            diff >= 70 -> 160
            diff >= 30 -> 80
            diff >= 10 -> 40
            else -> 20
        }
    }

    private fun wifiStandardName(result: ScanResult): String {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.R) return "Desconhecido"
        return when (result.wifiStandard) {
            ScanResult.WIFI_STANDARD_LEGACY -> "802.11a/b/g"
            ScanResult.WIFI_STANDARD_11N -> "Wi-Fi 4 (802.11n)"
            ScanResult.WIFI_STANDARD_11AC -> "Wi-Fi 5 (802.11ac)"
            ScanResult.WIFI_STANDARD_11AX -> "Wi-Fi 6 (802.11ax)"
            ScanResult.WIFI_STANDARD_11AD -> "WiGig (802.11ad)"
            else -> if (Build.VERSION.SDK_INT >= 33 &&
                result.wifiStandard == ScanResult.WIFI_STANDARD_11BE
            ) {
                "Wi-Fi 7 (802.11be)"
            } else {
                "Desconhecido"
            }
        }
    }

    private fun ping(host: String, count: Int, timeoutSeconds: Int): Map<String, Any?> {
        val target = host.trim()
        val started = System.currentTimeMillis()
        if (target.isEmpty()) {
            return pingResult(target, count, emptyList(), started, "Host vazio.")
        }

        val samples = mutableListOf<Double>()
        var error: String? = null
        val output = runPing(count, timeoutSeconds, target)
        if (output != null) {
            val regex = Regex("time[=<]\\s*([0-9.]+)\\s*ms")
            regex.findAll(output).forEach { match ->
                match.groupValues.getOrNull(1)?.toDoubleOrNull()?.let(samples::add)
            }
        } else {
            error = "Não foi possível executar o ping nativo."
        }

        if (samples.isEmpty()) {
            val reachable = try {
                InetAddress.getByName(target)
                    .isReachable(timeoutSeconds * 1000)
            } catch (_: Exception) {
                false
            }
            if (reachable) {
                samples.add(timeoutSeconds * 1000.0)
            }
        }

        return pingResult(target, count, samples, started, error)
    }

    private fun pingResult(
        host: String,
        count: Int,
        samples: List<Double>,
        startedAt: Long,
        error: String?,
    ): Map<String, Any?> {
        val received = samples.size
        val loss = if (count == 0) {
            100.0
        } else {
            ((count - received).toDouble() / count) * 100.0
        }
        var jitter = 0.0
        if (samples.size > 1) {
            var sum = 0.0
            for (index in 1 until samples.size) {
                sum += abs(samples[index] - samples[index - 1])
            }
            jitter = sum / (samples.size - 1)
        }
        return mapOf(
            "host" to host,
            "transmitted" to count,
            "received" to received,
            "lossPercent" to loss,
            "samples" to samples,
            "minMs" to samples.minOrNull(),
            "avgMs" to if (samples.isEmpty()) null else samples.average(),
            "maxMs" to samples.maxOrNull(),
            "jitterMs" to jitter,
            "durationMs" to (System.currentTimeMillis() - startedAt).toInt(),
            "error" to if (received == 0) (error ?: "Sem resposta.") else null,
        )
    }

    private fun traceroute(
        host: String,
        maxHops: Int,
        timeoutSeconds: Int,
    ): Map<String, Any?> {
        val target = host.trim()
        val started = System.currentTimeMillis()
        if (target.isEmpty()) {
            return mapOf(
                "host" to target,
                "hops" to emptyList<Map<String, Any?>>(),
                "reached" to false,
                "durationMs" to 0,
                "error" to "Host vazio.",
            )
        }

        val destination = try {
            InetAddress.getByName(target).hostAddress
        } catch (_: Exception) {
            null
        }

        val hops = mutableListOf<Map<String, Any?>>()
        var reached = false
        for (ttl in 1..maxHops) {
            val output = runPing(1, timeoutSeconds, target, ttl)
            var address: String? = null
            var rtt: Double? = null
            if (output != null) {
                val timeMatch = Regex("time[=<]\\s*([0-9.]+)\\s*ms").find(output)
                if (timeMatch != null) {
                    rtt = timeMatch.groupValues.getOrNull(1)?.toDoubleOrNull()
                    address = destination ?: target
                } else {
                    val fromMatch =
                        Regex("From\\s+([0-9]{1,3}(?:\\.[0-9]{1,3}){3})").find(output)
                    address = fromMatch?.groupValues?.getOrNull(1)
                }
            }
            hops.add(
                mapOf(
                    "hop" to ttl,
                    "address" to address,
                    "rttMs" to rtt,
                    "timedOut" to (address == null),
                ),
            )
            if (address != null && (destination == null || address == destination)) {
                reached = true
                break
            }
        }

        return mapOf(
            "host" to target,
            "hops" to hops,
            "reached" to reached,
            "durationMs" to (System.currentTimeMillis() - started).toInt(),
            "error" to if (hops.isEmpty()) {
                "Traceroute não suportado neste dispositivo."
            } else {
                null
            },
        )
    }

    private fun pingBinary(): String {
        val system = File("/system/bin/ping")
        return if (system.exists()) system.absolutePath else "ping"
    }

    private fun runPing(
        count: Int,
        timeoutSeconds: Int,
        host: String,
        ttl: Int? = null,
    ): String? {
        val command = mutableListOf(
            pingBinary(),
            "-c",
            count.toString(),
            "-W",
            timeoutSeconds.toString(),
        )
        if (ttl != null) {
            command.add("-t")
            command.add(ttl.toString())
        }
        command.add(host)
        val timeout = if (ttl != null) {
            timeoutSeconds + 3
        } else {
            (timeoutSeconds * count) + 5
        }
        return runProcess(command, timeout)
    }

    private fun runProcess(command: List<String>, timeoutSeconds: Int): String? {        return try {
            val process = ProcessBuilder(command)
                .redirectErrorStream(true)
                .start()
            val buffer = StringBuilder()
            val reader = Thread {
                try {
                    process.inputStream.bufferedReader().useLines { lines ->
                        lines.forEach { buffer.appendLine(it) }
                    }
                } catch (_: Exception) {
                    // Processo encerrado.
                }
            }
            reader.isDaemon = true
            reader.start()
            val finished = process.waitFor(timeoutSeconds.toLong(), TimeUnit.SECONDS)
            if (!finished) {
                process.destroyForcibly()
                reader.join(1000)
                return buffer.toString().ifBlank { null }
            }
            reader.join(1000)
            buffer.toString().ifBlank { null }
        } catch (_: Exception) {
            null
        }
    }

    private fun arpTable(): List<Map<String, Any?>> {
        val rows = mutableListOf<Map<String, Any?>>()
        try {
            val file = File("/proc/net/arp")
            if (!file.exists()) return rows
            file.forEachLine { line ->
                val trimmed = line.trim()
                if (trimmed.isEmpty() || trimmed.startsWith("IP address")) {
                    return@forEachLine
                }
                val parts = trimmed.split(Regex("\\s+"))
                if (parts.size >= 4) {
                    val ip = parts[0]
                    val flags = parts[2]
                    val mac = parts[3]
                    if (flags != "0x0" && mac != "00:00:00:00:00:00") {
                        rows.add(
                            mapOf(
                                "ip" to ip,
                                "mac" to mac,
                                "device" to (parts.getOrNull(5) ?: ""),
                                "flags" to flags,
                            ),
                        )
                    }
                }
            }
        } catch (_: Exception) {
            // /proc/net/arp inacessível.
        }
        return rows
    }

    private fun startMonitor() {
        stopMonitor()
        val runnable = object : Runnable {
            override fun run() {
                try {
                    eventSink?.success(connectionInfo())
                } catch (_: Exception) {
                    // Mantém o monitor vivo mesmo em falhas pontuais.
                }
                mainHandler.postDelayed(this, 4000)
            }
        }
        monitorRunnable = runnable
        mainHandler.post(runnable)
    }

    private fun stopMonitor() {
        monitorRunnable?.let { mainHandler.removeCallbacks(it) }
        monitorRunnable = null
    }
}
