import 'wifi_network.dart';

class ConnectionSnapshot {
  const ConnectionSnapshot({
    this.ssid = '',
    this.bssid = '',
    this.ipAddress,
    this.gateway,
    this.dnsServers = const [],
    this.linkSpeedMbps,
    this.rssi,
    this.frequencyMhz,
    this.interfaceName,
    this.prefixLength,
    this.isWifi = false,
    this.isConnected = false,
    this.isVpn = false,
    this.isMetered = false,
    this.wifiEnabled = false,
    this.locationEnabled = false,
    this.publicIp,
  });

  final String ssid;
  final String bssid;
  final String? ipAddress;
  final String? gateway;
  final List<String> dnsServers;
  final int? linkSpeedMbps;
  final int? rssi;
  final int? frequencyMhz;
  final String? interfaceName;
  final int? prefixLength;
  final bool isWifi;
  final bool isConnected;
  final bool isVpn;
  final bool isMetered;
  final bool wifiEnabled;
  final bool locationEnabled;
  final String? publicIp;

  String get displaySsid => ssid.trim().isEmpty ? 'Rede desconhecida' : ssid;
  int? get channel => frequencyMhz == null ? null : _channelOf(frequencyMhz!);
  String get band => frequencyMhz == null ? '—' : _bandOf(frequencyMhz!);

  static int? _channelOf(int frequency) {
    if (frequency == 2484) return 14;
    if (frequency >= 2412 && frequency <= 2472) {
      return ((frequency - 2407) / 5).round();
    }
    if (frequency >= 5000 && frequency < 5925) {
      return ((frequency - 5000) / 5).round();
    }
    if (frequency >= 5925) return ((frequency - 5950) / 5).round();
    return null;
  }

  static String _bandOf(int frequency) {
    if (frequency < 2500) return '2.4 GHz';
    if (frequency < 5925) return '5 GHz';
    return '6 GHz';
  }

  factory ConnectionSnapshot.fromNative(Map<String, dynamic> map) {
    final dnsRaw = map['dnsServers'];
    final dns = dnsRaw is List
        ? dnsRaw.map((e) => e.toString()).toList(growable: false)
        : const <String>[];
    return ConnectionSnapshot(
      ssid: (map['ssid'] as String?) ?? '',
      bssid: (map['bssid'] as String?) ?? '',
      ipAddress: map['ipAddress'] as String?,
      gateway: map['gateway'] as String?,
      dnsServers: dns,
      linkSpeedMbps: (map['linkSpeedMbps'] as num?)?.toInt(),
      rssi: (map['rssi'] as num?)?.toInt(),
      frequencyMhz: (map['frequency'] as num?)?.toInt(),
      interfaceName: map['interfaceName'] as String?,
      prefixLength: (map['prefixLength'] as num?)?.toInt(),
      isWifi: (map['isWifi'] as bool?) ?? false,
      isConnected: (map['isConnected'] as bool?) ?? false,
      isVpn: (map['isVpn'] as bool?) ?? false,
      isMetered: (map['isMetered'] as bool?) ?? false,
      wifiEnabled: (map['wifiEnabled'] as bool?) ?? false,
      locationEnabled: (map['locationEnabled'] as bool?) ?? false,
      publicIp: map['publicIp'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
    'ssid': ssid,
    'bssid': bssid,
    'ipAddress': ipAddress,
    'gateway': gateway,
    'dnsServers': dnsServers,
    'linkSpeedMbps': linkSpeedMbps,
    'rssi': rssi,
    'frequencyMhz': frequencyMhz,
    'interfaceName': interfaceName,
    'prefixLength': prefixLength,
    'isWifi': isWifi,
    'isConnected': isConnected,
    'isVpn': isVpn,
    'isMetered': isMetered,
    'wifiEnabled': wifiEnabled,
    'locationEnabled': locationEnabled,
  };
}

class WifiScanResponse {
  WifiScanResponse({
    required this.networks,
    required this.scanStarted,
    required this.fromCache,
    this.error,
    DateTime? scannedAt,
  }) : scannedAt = scannedAt ?? DateTime.now();

  final List<WifiNetwork> networks;
  final bool scanStarted;
  final bool fromCache;
  final String? error;
  final DateTime scannedAt;
}

class PingReport {
  const PingReport({
    required this.host,
    required this.transmitted,
    required this.received,
    required this.lossPercent,
    required this.samples,
    this.minMs,
    this.avgMs,
    this.maxMs,
    this.jitterMs,
    this.error,
    this.durationMs,
  });

  final String host;
  final int transmitted;
  final int received;
  final double lossPercent;
  final List<double> samples;
  final double? minMs;
  final double? avgMs;
  final double? maxMs;
  final double? jitterMs;
  final String? error;
  final int? durationMs;

  bool get success => received > 0;

  factory PingReport.fromNative(Map<String, dynamic> map) {
    final samples =
        (map['samples'] as List?)
            ?.map((e) => (e as num).toDouble())
            .toList(growable: false) ??
        const <double>[];
    return PingReport(
      host: (map['host'] as String?) ?? '',
      transmitted: (map['transmitted'] as num?)?.toInt() ?? 0,
      received: (map['received'] as num?)?.toInt() ?? 0,
      lossPercent: (map['lossPercent'] as num?)?.toDouble() ?? 0,
      samples: samples,
      minMs: (map['minMs'] as num?)?.toDouble(),
      avgMs: (map['avgMs'] as num?)?.toDouble(),
      maxMs: (map['maxMs'] as num?)?.toDouble(),
      jitterMs: (map['jitterMs'] as num?)?.toDouble(),
      error: map['error'] as String?,
      durationMs: (map['durationMs'] as num?)?.toInt(),
    );
  }

  static PingReport failure(String host, String error) => PingReport(
    host: host,
    transmitted: 0,
    received: 0,
    lossPercent: 100,
    samples: const [],
    error: error,
  );

  Map<String, dynamic> toJson() => {
    'host': host,
    'transmitted': transmitted,
    'received': received,
    'lossPercent': lossPercent,
    'samples': samples,
    'minMs': minMs,
    'avgMs': avgMs,
    'maxMs': maxMs,
    'jitterMs': jitterMs,
    'durationMs': durationMs,
  };
}

class TracerouteHop {
  const TracerouteHop({
    required this.hop,
    this.address,
    this.rttMs,
    this.timedOut = false,
  });

  final int hop;
  final String? address;
  final double? rttMs;
  final bool timedOut;

  factory TracerouteHop.fromNative(Map<String, dynamic> map) {
    return TracerouteHop(
      hop: (map['hop'] as num?)?.toInt() ?? 0,
      address: map['address'] as String?,
      rttMs: (map['rttMs'] as num?)?.toDouble(),
      timedOut: (map['timedOut'] as bool?) ?? false,
    );
  }
}

class TracerouteReport {
  const TracerouteReport({
    required this.host,
    required this.hops,
    required this.reached,
    this.durationMs,
    this.error,
  });

  final String host;
  final List<TracerouteHop> hops;
  final bool reached;
  final int? durationMs;
  final String? error;

  factory TracerouteReport.fromNative(Map<String, dynamic> map) {
    final rawHops = (map['hops'] as List?) ?? const [];
    return TracerouteReport(
      host: (map['host'] as String?) ?? '',
      hops: rawHops
          .whereType<Map>()
          .map((e) => TracerouteHop.fromNative(Map<String, dynamic>.from(e)))
          .toList(growable: false),
      reached: (map['reached'] as bool?) ?? false,
      durationMs: (map['durationMs'] as num?)?.toInt(),
      error: map['error'] as String?,
    );
  }
}

class NetworkInterfaceInfo {
  const NetworkInterfaceInfo({
    this.interfaceName,
    this.ipAddress,
    this.prefixLength,
    this.gateway,
    this.dnsServers = const [],
    this.macAddress,
    this.isWifi = false,
  });

  final String? interfaceName;
  final String? ipAddress;
  final int? prefixLength;
  final String? gateway;
  final List<String> dnsServers;
  final String? macAddress;
  final bool isWifi;

  String get subnetMask {
    final prefix = prefixLength;
    if (prefix == null) return '—';
    if (prefix == 0) return '0.0.0.0';
    final mask = (0xFFFFFFFF << (32 - prefix)) & 0xFFFFFFFF;
    return '${(mask >> 24) & 0xFF}.${(mask >> 16) & 0xFF}.'
        '${(mask >> 8) & 0xFF}.${mask & 0xFF}';
  }

  String get cidr => ipAddress == null ? '—' : '$ipAddress/$prefixLength';

  factory NetworkInterfaceInfo.fromNative(Map<String, dynamic> map) {
    final dnsRaw = map['dnsServers'];
    return NetworkInterfaceInfo(
      interfaceName: map['interfaceName'] as String?,
      ipAddress: map['ipAddress'] as String?,
      prefixLength: (map['prefixLength'] as num?)?.toInt(),
      gateway: map['gateway'] as String?,
      dnsServers: dnsRaw is List
          ? dnsRaw.map((e) => e.toString()).toList(growable: false)
          : const [],
      macAddress: map['macAddress'] as String?,
      isWifi: (map['isWifi'] as bool?) ?? false,
    );
  }
}

class DeviceCapabilities {
  const DeviceCapabilities({
    required this.sdkInt,
    required this.locationEnabled,
    required this.wifiEnabled,
    this.manufacturer = '',
    this.model = '',
    this.release = '',
  });

  final int sdkInt;
  final bool locationEnabled;
  final bool wifiEnabled;
  final String manufacturer;
  final String model;
  final String release;

  factory DeviceCapabilities.fromNative(Map<String, dynamic> map) {
    return DeviceCapabilities(
      sdkInt: (map['sdkInt'] as num?)?.toInt() ?? 0,
      locationEnabled: (map['locationEnabled'] as bool?) ?? false,
      wifiEnabled: (map['wifiEnabled'] as bool?) ?? false,
      manufacturer: (map['manufacturer'] as String?) ?? '',
      model: (map['model'] as String?) ?? '',
      release: (map['release'] as String?) ?? '',
    );
  }
}

class LocalNetworkInfo {
  const LocalNetworkInfo({
    required this.interfaceInfo,
    required this.hostRange,
    required this.scanLimited,
  });

  final NetworkInterfaceInfo interfaceInfo;
  final List<String> hostRange;
  final bool scanLimited;
}
