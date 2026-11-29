abstract final class Validators {
  static final RegExp _ipv4 = RegExp(
    r'^(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})$',
  );
  static final RegExp _hostname = RegExp(
    r'^(?=.{1,253}$)([a-zA-Z0-9_](?:[a-zA-Z0-9_-]{0,61}[a-zA-Z0-9_])?\.)*'
    r'[a-zA-Z0-9_](?:[a-zA-Z0-9_-]{0,61}[a-zA-Z0-9_])?$',
  );

  static bool isValidIpv4(String value) {
    final match = _ipv4.firstMatch(value.trim());
    if (match == null) return false;
    for (var i = 1; i <= 4; i++) {
      final octet = int.tryParse(match.group(i)!);
      if (octet == null || octet < 0 || octet > 255) return false;
    }
    return true;
  }

  static bool isValidIpv6(String value) {
    try {
      final uri = Uri.parse('http://[$value]');
      return uri.host.contains(':');
    } catch (_) {
      return false;
    }
  }

  static bool isValidIp(String value) =>
      isValidIpv4(value) || isValidIpv6(value);

  static bool isValidHostname(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty || trimmed.length > 253) return false;
    if (isValidIp(trimmed)) return true;
    return _hostname.hasMatch(trimmed);
  }

  static bool isValidCidr(String value) {
    final parts = value.trim().split('/');
    if (parts.length != 2) return false;
    if (!isValidIpv4(parts[0])) return false;
    final prefix = int.tryParse(parts[1]);
    return prefix != null && prefix >= 0 && prefix <= 32;
  }

  static bool isValidPort(int port) => port >= 1 && port <= 65535;

  static bool isValidHttpUrl(String value) {
    final uri = Uri.tryParse(value.trim());
    return uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty;
  }

  static bool isValidMac(String value) {
    return RegExp(r'^([0-9A-Fa-f]{2}:){5}[0-9A-Fa-f]{2}$')
        .hasMatch(value.trim());
  }

  static String? validateHost(String? value) {
    if (value == null || value.trim().isEmpty) return 'Informe um host ou IP';
    if (!isValidHostname(value)) return 'Host inválido';
    return null;
  }

  static String? validateIp(String? value) {
    if (value == null || value.trim().isEmpty) return 'Informe um endereço IP';
    if (!isValidIpv4(value)) return 'IPv4 inválido';
    return null;
  }

  static String? validateCidr(String? value) {
    if (value == null || value.trim().isEmpty) return 'Informe um CIDR';
    if (!isValidCidr(value)) return 'Exemplo válido: 192.168.1.0/24';
    return null;
  }

  static String? validateUrl(String? value) {
    if (value == null || value.trim().isEmpty) return 'Informe uma URL';
    if (!isValidHttpUrl(value)) return 'Use http:// ou https://';
    return null;
  }
}
