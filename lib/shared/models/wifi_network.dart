import '../../core/utils/formatters.dart';

enum WifiSecurity {
  open('Aberta', 'OPEN'),
  owe('OWE', 'OWE'),
  wep('WEP', 'WEP'),
  wpa('WPA', 'WPA'),
  wpa2('WPA2', 'WPA2'),
  wpa2Wpa3('WPA2/WPA3', 'WPA2/WPA3'),
  wpa3('WPA3', 'WPA3'),
  enterprise('Enterprise', 'EAP'),
  unknown('Desconhecida', '?');

  const WifiSecurity(this.label, this.shortLabel);

  final String label;
  final String shortLabel;

  bool get isOpen => this == WifiSecurity.open;
  bool get isLegacy => this == WifiSecurity.wep || this == WifiSecurity.wpa;
  bool get isSecure =>
      this == WifiSecurity.wpa2 ||
      this == WifiSecurity.wpa2Wpa3 ||
      this == WifiSecurity.wpa3 ||
      this == WifiSecurity.enterprise;

  static WifiSecurity parse(String capabilities) {
    final caps = capabilities.toUpperCase();
    final hasWpa3 = caps.contains('WPA3') || caps.contains('SAE');
    final hasWpa2 = caps.contains('WPA2');
    final hasWpa =
        RegExp(r'(^|\s)WPA(\s|$)').hasMatch(caps) ||
        caps.contains('WPA-PSK') ||
        caps.contains('WPA ');
    final eap = caps.contains('EAP') || caps.contains('802.1X');

    if (caps.contains('WEP')) return WifiSecurity.wep;
    if (caps.contains('OWE')) return WifiSecurity.owe;
    if (hasWpa3 && hasWpa2) return WifiSecurity.wpa2Wpa3;
    if (hasWpa3) return WifiSecurity.wpa3;
    if (eap && (hasWpa2 || hasWpa)) return WifiSecurity.enterprise;
    if (hasWpa2) return WifiSecurity.wpa2;
    if (hasWpa) return WifiSecurity.wpa;
    return WifiSecurity.open;
  }
}

class WifiNetwork {
  const WifiNetwork({
    required this.ssid,
    required this.bssid,
    required this.rssi,
    required this.frequencyMhz,
    required this.capabilities,
    this.channelWidthMhz = 20,
    this.centerFreq0 = 0,
    this.centerFreq1 = 0,
    this.wifiStandard = 'Desconhecido',
    this.vendor = 'Desconhecido',
    this.lastSeen,
    this.isConnected = false,
    this.isPasspoint = false,
  });

  final String ssid;
  final String bssid;
  final int rssi;
  final int frequencyMhz;
  final int channelWidthMhz;
  final int centerFreq0;
  final int centerFreq1;
  final String capabilities;
  final String wifiStandard;
  final String vendor;
  final DateTime? lastSeen;
  final bool isConnected;
  final bool isPasspoint;

  String get displaySsid => ssid.trim().isEmpty ? 'Rede oculta' : ssid;

  int? get channel => Formatters.frequencyToChannel(frequencyMhz);
  String get band => Formatters.band(frequencyMhz);
  String get bandShort => Formatters.bandShort(frequencyMhz);
  WifiSecurity get security => WifiSecurity.parse(capabilities);
  int get signalPercent => Formatters.signalPercent(rssi);
  String get signalQuality => Formatters.signalLabel(rssi);

  factory WifiNetwork.fromNative(
    Map<String, dynamic> map, {
    String vendor = 'Desconhecido',
    bool isConnected = false,
  }) {
    final timestampMicros = (map['timestampMicros'] as num?)?.toInt();
    return WifiNetwork(
      ssid: (map['ssid'] as String?)?.trim() ?? '',
      bssid: (map['bssid'] as String?) ?? '',
      rssi: (map['rssi'] as num?)?.toInt() ?? -100,
      frequencyMhz: (map['frequency'] as num?)?.toInt() ?? 0,
      channelWidthMhz: (map['channelWidth'] as num?)?.toInt() ?? 20,
      centerFreq0: (map['centerFreq0'] as num?)?.toInt() ?? 0,
      centerFreq1: (map['centerFreq1'] as num?)?.toInt() ?? 0,
      capabilities: (map['capabilities'] as String?) ?? '',
      wifiStandard: (map['wifiStandard'] as String?) ?? 'Desconhecido',
      vendor: vendor,
      lastSeen: timestampMicros == null
          ? DateTime.now()
          : DateTime.fromMicrosecondsSinceEpoch(timestampMicros),
      isConnected: isConnected,
      isPasspoint: (map['isPasspoint'] as bool?) ?? false,
    );
  }

  Map<String, dynamic> toJson() => {
    'ssid': ssid,
    'bssid': bssid,
    'rssi': rssi,
    'frequency': frequencyMhz,
    'channelWidth': channelWidthMhz,
    'capabilities': capabilities,
    'wifiStandard': wifiStandard,
    'vendor': vendor,
    'channel': channel,
    'band': band,
    'security': security.label,
    'isConnected': isConnected,
    'lastSeen': lastSeen?.toIso8601String(),
  };

  WifiNetwork copyWith({
    int? rssi,
    String? vendor,
    DateTime? lastSeen,
    bool? isConnected,
  }) {
    return WifiNetwork(
      ssid: ssid,
      bssid: bssid,
      rssi: rssi ?? this.rssi,
      frequencyMhz: frequencyMhz,
      channelWidthMhz: channelWidthMhz,
      centerFreq0: centerFreq0,
      centerFreq1: centerFreq1,
      capabilities: capabilities,
      wifiStandard: wifiStandard,
      vendor: vendor ?? this.vendor,
      lastSeen: lastSeen ?? this.lastSeen,
      isConnected: isConnected ?? this.isConnected,
      isPasspoint: isPasspoint,
    );
  }
}
