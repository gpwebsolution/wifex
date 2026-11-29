import '../../core/network/oui_lookup.dart';

class LanDevice {
  const LanDevice({
    required this.ip,
    this.mac,
    this.hostname,
    this.vendor,
    this.rttMs,
    this.openPorts = const [],
    this.isKnown = false,
    this.isGateway = false,
    this.customName,
    this.notes,
    this.lastSeen,
    this.isOnline = true,
  });

  final String ip;
  final String? mac;
  final String? hostname;
  final String? vendor;
  final double? rttMs;
  final List<int> openPorts;
  final bool isKnown;
  final bool isGateway;
  final String? customName;
  final String? notes;
  final DateTime? lastSeen;
  final bool isOnline;

  String get displayName {
    if (customName != null && customName!.trim().isNotEmpty) {
      return customName!.trim();
    }
    if (hostname != null && hostname!.trim().isNotEmpty) {
      return hostname!.trim();
    }
    return ip;
  }

  String get displayVendor {
    if (vendor != null && vendor!.isNotEmpty && vendor != 'Desconhecido') {
      return vendor!;
    }
    if (OuiLookup.isLocallyAdministered(mac)) return 'MAC aleatório';
    return 'Fabricante não identificado';
  }

  LanDevice copyWith({
    String? mac,
    String? hostname,
    String? vendor,
    double? rttMs,
    List<int>? openPorts,
    bool? isKnown,
    bool? isGateway,
    String? customName,
    String? notes,
    DateTime? lastSeen,
    bool? isOnline,
  }) {
    return LanDevice(
      ip: ip,
      mac: mac ?? this.mac,
      hostname: hostname ?? this.hostname,
      vendor: vendor ?? this.vendor,
      rttMs: rttMs ?? this.rttMs,
      openPorts: openPorts ?? this.openPorts,
      isKnown: isKnown ?? this.isKnown,
      isGateway: isGateway ?? this.isGateway,
      customName: customName ?? this.customName,
      notes: notes ?? this.notes,
      lastSeen: lastSeen ?? this.lastSeen,
      isOnline: isOnline ?? this.isOnline,
    );
  }

  Map<String, dynamic> toJson() => {
    'ip': ip,
    'mac': mac,
    'hostname': hostname,
    'vendor': vendor,
    'rttMs': rttMs,
    'openPorts': openPorts,
    'isKnown': isKnown,
    'isGateway': isGateway,
    'customName': customName,
    'notes': notes,
    'lastSeen': lastSeen?.toIso8601String(),
    'isOnline': isOnline,
  };
}
