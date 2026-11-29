import '../errors/app_exception.dart';

class SubnetInfo {
  const SubnetInfo({
    required this.input,
    required this.prefix,
    required this.ipInt,
    required this.networkInt,
    required this.broadcastInt,
    required this.maskInt,
    required this.hostCount,
  });

  final String input;
  final int prefix;
  final int ipInt;
  final int networkInt;
  final int broadcastInt;
  final int maskInt;
  final int hostCount;

  factory SubnetInfo.parse(String cidr) {
    final trimmed = cidr.trim();
    final parts = trimmed.split('/');
    if (parts.length != 2) {
      throw const ValidationException(
        'CIDR inválido. Use o formato 192.168.1.10/24.',
      );
    }
    final ip = parts[0];
    final prefix = int.tryParse(parts[1]);
    if (prefix == null || prefix < 0 || prefix > 32) {
      throw const ValidationException('Prefixo deve estar entre 0 e 32.');
    }
    final octets = ip.split('.');
    if (octets.length != 4) {
      throw const ValidationException('Endereço IPv4 inválido.');
    }
    var ipInt = 0;
    for (final octet in octets) {
      final value = int.tryParse(octet);
      if (value == null || value < 0 || value > 255) {
        throw const ValidationException('Endereço IPv4 inválido.');
      }
      ipInt = (ipInt << 8) | value;
    }

    final maskInt = prefix == 0
        ? 0
        : (0xFFFFFFFF << (32 - prefix)) & 0xFFFFFFFF;
    final networkInt = ipInt & maskInt;
    final broadcastInt = (networkInt | (~maskInt & 0xFFFFFFFF)) & 0xFFFFFFFF;
    final int hostCount;
    if (prefix == 32) {
      hostCount = 1;
    } else if (prefix == 31) {
      hostCount = 2;
    } else {
      hostCount = (1 << (32 - prefix)) - 2;
    }

    return SubnetInfo(
      input: trimmed,
      prefix: prefix,
      ipInt: ipInt,
      networkInt: networkInt,
      broadcastInt: broadcastInt,
      maskInt: maskInt,
      hostCount: hostCount,
    );
  }

  String get ipAddress => intToIp(ipInt);
  String get networkAddress => intToIp(networkInt);
  String get broadcastAddress => intToIp(broadcastInt);
  String get mask => intToIp(maskInt);
  String get wildcard => intToIp(~maskInt & 0xFFFFFFFF);

  String get firstHost {
    if (prefix >= 31) return networkAddress;
    return intToIp(networkInt + 1);
  }

  String get lastHost {
    if (prefix >= 31) return broadcastAddress;
    return intToIp(broadcastInt - 1);
  }

  String get hostRange => '$firstHost — $lastHost';
  String get cidr => '$networkAddress/$prefix';
  bool get isPrivate => isPrivateIp(networkInt);

  static String intToIp(int value) {
    return '${(value >> 24) & 0xFF}.${(value >> 16) & 0xFF}.'
        '${(value >> 8) & 0xFF}.${value & 0xFF}';
  }

  static bool isPrivateIp(int value) {
    final first = (value >> 24) & 0xFF;
    final second = (value >> 16) & 0xFF;
    if (first == 10) return true;
    if (first == 172 && second >= 16 && second <= 31) return true;
    if (first == 192 && second == 168) return true;
    if (first == 127) return true;
    if (first == 169 && second == 254) return true;
    return false;
  }

  static int ipToInt(String ip) {
    final parts = ip.split('.');
    if (parts.length != 4) {
      throw const ValidationException('Endereço IPv4 inválido.');
    }
    var value = 0;
    for (final part in parts) {
      final octet = int.tryParse(part);
      if (octet == null || octet < 0 || octet > 255) {
        throw const ValidationException('Endereço IPv4 inválido.');
      }
      value = (value << 8) | octet;
    }
    return value;
  }

  static List<String> hostsInRange(
    String startIp,
    String endIp, {
    int limit = 254,
  }) {
    final start = ipToInt(startIp);
    final end = ipToInt(endIp);
    if (end < start) {
      throw const ValidationException('Faixa de IP inválida.');
    }
    final total = end - start + 1;
    if (total > limit) {
      throw ValidationException(
        'Faixa grande demais: $total hosts. Limite de $limit por varredura.',
      );
    }
    return List.generate(total, (index) => intToIp(start + index));
  }
}
