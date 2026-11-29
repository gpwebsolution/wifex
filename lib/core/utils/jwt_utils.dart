import 'dart:convert';

class JwtInspection {
  const JwtInspection({
    this.header,
    this.payload,
    this.headerJson,
    this.payloadJson,
    this.error,
    this.expiresAt,
    this.issuedAt,
    this.notBefore,
    this.expired = false,
    this.warnings = const [],
  });

  final Map<String, dynamic>? header;
  final Map<String, dynamic>? payload;
  final String? headerJson;
  final String? payloadJson;
  final String? error;
  final DateTime? expiresAt;
  final DateTime? issuedAt;
  final DateTime? notBefore;
  final bool expired;
  final List<String> warnings;

  bool get hasToken => header != null && payload != null;
}

class JwtUtils {
  static const _pretty = JsonEncoder.withIndent('  ');

  static JwtInspection inspect(String token) {
    final value = token.trim();
    if (value.isEmpty) {
      return const JwtInspection(error: 'Cole um JWT para inspecionar.');
    }
    final parts = value.split('.');
    if (parts.length != 3) {
      return const JwtInspection(
        error: 'Um JWT válido tem três partes separadas por ponto.',
      );
    }

    try {
      final header = _decodePart(parts[0]);
      final payload = _decodePart(parts[1]);
      final now = DateTime.now();
      final expiresAt = _epoch(payload['exp']);
      final issuedAt = _epoch(payload['iat']);
      final notBefore = _epoch(payload['nbf']);
      final expired = expiresAt != null && now.isAfter(expiresAt);

      final warnings = <String>[];
      final alg = (header['alg'] ?? '').toString();
      if (alg.isEmpty) {
        warnings.add('Header sem o campo "alg".');
      } else if (alg.toLowerCase() == 'none') {
        warnings.add('Algoritmo "none": a assinatura está desativada.');
      } else if (alg.startsWith('HS')) {
        warnings.add(
          'HMAC simétrico ($alg): o segredo é compartilhado entre emissor e '
          'validador. Verifique força e rotação.',
        );
      } else if (alg.startsWith('RS') ||
          alg.startsWith('PS') ||
          alg.startsWith('ES')) {
        warnings.add(
          'Assinatura assimétrica ($alg): confirme a chave pública e a lista '
          'de algoritmos aceitos.',
        );
      }

      if (expiresAt == null) {
        warnings.add('Sem claim "exp": o token não expira.');
      } else if (expired) {
        warnings.add('Token expirado em ${_date(expiresAt)}.');
      }

      if (notBefore != null && now.isBefore(notBefore)) {
        warnings.add('Token ainda não válido (nbf em ${_date(notBefore)}).');
      }
      if (issuedAt != null &&
          issuedAt.isAfter(now.add(const Duration(minutes: 5)))) {
        warnings.add('Claim "iat" está no futuro.');
      }
      if (payload['iss'] == null) {
        warnings.add('Sem emissor ("iss").');
      }
      if (payload['aud'] == null) {
        warnings.add('Sem audiência ("aud").');
      }
      if (payload['sub'] == null) {
        warnings.add('Sem sujeito ("sub").');
      }

      return JwtInspection(
        header: header,
        payload: payload,
        headerJson: _pretty.convert(header),
        payloadJson: _pretty.convert(payload),
        expiresAt: expiresAt,
        issuedAt: issuedAt,
        notBefore: notBefore,
        expired: expired,
        warnings: warnings,
      );
    } catch (error) {
      return JwtInspection(error: 'Falha ao decodificar o JWT: $error');
    }
  }

  static Map<String, dynamic> _decodePart(String part) {
    final normalized = base64Url.normalize(part);
    final decoded = utf8.decode(base64Url.decode(normalized));
    final json = jsonDecode(decoded);
    if (json is! Map<String, dynamic>) {
      throw const FormatException('Conteúdo não é um objeto JSON.');
    }
    return json;
  }

  static DateTime? _epoch(Object? value) {
    if (value is num) {
      return DateTime.fromMillisecondsSinceEpoch(
        (value * 1000).round(),
        isUtc: true,
      );
    }
    return null;
  }

  static String _date(DateTime value) {
    final local = value.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${local.year}-${two(local.month)}-${two(local.day)} '
        '${two(local.hour)}:${two(local.minute)}';
  }
}
