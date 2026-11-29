import 'http_service.dart';

enum HeaderStatus { pass, warn, fail, info }

class HeaderFinding {
  const HeaderFinding({
    required this.name,
    required this.value,
    required this.status,
    required this.detail,
  });

  final String name;
  final String? value;
  final HeaderStatus status;
  final String detail;
}

class SecurityHeadersReport {
  const SecurityHeadersReport({
    required this.url,
    required this.finalUrl,
    required this.statusCode,
    required this.score,
    required this.grade,
    required this.findings,
  });

  final String url;
  final String finalUrl;
  final int statusCode;
  final int score;
  final String grade;
  final List<HeaderFinding> findings;
}

class SecurityHeadersAuditor {
  static SecurityHeadersReport audit(HttpTestResult result) {
    final headers = <String, String>{};
    result.headers.forEach((key, values) {
      headers[key.toLowerCase()] = values.join(', ');
    });

    final findings = <HeaderFinding>[];
    var earned = 0;
    var max = 0;

    void add(
      String name,
      HeaderStatus status,
      String detail, {
      int weight = 0,
      String? value,
    }) {
      findings.add(
        HeaderFinding(name: name, value: value, status: status, detail: detail),
      );
      max += weight;
      if (status == HeaderStatus.pass) earned += weight;
      if (status == HeaderStatus.warn) earned += (weight / 2).round();
    }

    final isHttps = result.finalUrl.toLowerCase().startsWith('https://');
    final hsts = headers['strict-transport-security'];
    if (!isHttps) {
      add(
        'Strict-Transport-Security',
        HeaderStatus.info,
        'Avaliação de HSTS só se aplica a URLs HTTPS.',
        weight: 15,
        value: hsts,
      );
    } else if (hsts == null || hsts.isEmpty) {
      add(
        'Strict-Transport-Security',
        HeaderStatus.fail,
        'Ausente. Adicione max-age de pelo menos 1 ano e includeSubDomains.',
        weight: 15,
      );
    } else {
      final lower = hsts.toLowerCase();
      final age =
          int.tryParse(
            RegExp(r'max-age=(\d+)').firstMatch(lower)?.group(1) ?? '',
          ) ??
          0;
      if (age < 31536000) {
        add(
          'Strict-Transport-Security',
          HeaderStatus.warn,
          'max-age abaixo de 31536000. Valor atual: $hsts.',
          weight: 15,
          value: hsts,
        );
      } else if (!lower.contains('includesubdomains')) {
        add(
          'Strict-Transport-Security',
          HeaderStatus.warn,
          'Forte, mas sem includeSubDomains.',
          weight: 15,
          value: hsts,
        );
      } else {
        add(
          'Strict-Transport-Security',
          HeaderStatus.pass,
          'HSTS forte configurado.',
          weight: 15,
          value: hsts,
        );
      }
    }

    final csp = headers['content-security-policy'];
    if (csp == null || csp.isEmpty) {
      add(
        'Content-Security-Policy',
        HeaderStatus.fail,
        'Ausente. Defina uma CSP com default-src e script-src restritivos.',
        weight: 20,
      );
    } else {
      final lower = csp.toLowerCase();
      final issues = <String>[];
      if (!lower.contains('default-src') && !lower.contains('script-src')) {
        issues.add('sem default-src/script-src');
      }
      if (lower.contains("'unsafe-inline'")) issues.add('unsafe-inline');
      if (lower.contains("'unsafe-eval'")) issues.add('unsafe-eval');
      if (issues.isEmpty) {
        add(
          'Content-Security-Policy',
          HeaderStatus.pass,
          'CSP presente e sem diretivas inseguras óbvias.',
          weight: 20,
          value: csp,
        );
      } else {
        add(
          'Content-Security-Policy',
          HeaderStatus.warn,
          'Presente, mas com pontos de atenção: ${issues.join(', ')}.',
          weight: 20,
          value: csp,
        );
      }
    }

    final nosniff = headers['x-content-type-options'];
    add(
      'X-Content-Type-Options',
      (nosniff ?? '').toLowerCase().contains('nosniff')
          ? HeaderStatus.pass
          : HeaderStatus.fail,
      (nosniff ?? '').toLowerCase().contains('nosniff')
          ? 'nosniff ativo.'
          : 'Ausente ou inválido. Use nosniff.',
      weight: 10,
      value: nosniff,
    );

    final frame = headers['x-frame-options'];
    final cspFrame = (csp ?? '').toLowerCase().contains('frame-ancestors');
    final frameOk =
        frame != null &&
        (frame.toUpperCase().contains('DENY') ||
            frame.toUpperCase().contains('SAMEORIGIN'));
    if (frameOk || cspFrame) {
      add(
        'X-Frame-Options / frame-ancestors',
        HeaderStatus.pass,
        cspFrame
            ? 'Proteção contra framing via CSP.'
            : 'Proteção contra framing via X-Frame-Options.',
        weight: 10,
        value: frame,
      );
    } else {
      add(
        'X-Frame-Options / frame-ancestors',
        HeaderStatus.fail,
        'Ausente. Use DENY/SAMEORIGIN ou frame-ancestors na CSP.',
        weight: 10,
        value: frame,
      );
    }

    final referrer = headers['referrer-policy'];
    if (referrer == null || referrer.isEmpty) {
      add(
        'Referrer-Policy',
        HeaderStatus.fail,
        'Ausente. Prefira no-referrer ou strict-origin-when-cross-origin.',
        weight: 10,
      );
    } else {
      final lower = referrer.toLowerCase();
      if (lower.contains('unsafe-url') ||
          lower.contains('no-referrer-when-downgrade')) {
        add(
          'Referrer-Policy',
          HeaderStatus.warn,
          'Política permissiva: $referrer.',
          weight: 10,
          value: referrer,
        );
      } else {
        add(
          'Referrer-Policy',
          HeaderStatus.pass,
          'Política de referrer definida.',
          weight: 10,
          value: referrer,
        );
      }
    }

    final permissions = headers['permissions-policy'];
    add(
      'Permissions-Policy',
      permissions == null || permissions.isEmpty
          ? HeaderStatus.warn
          : HeaderStatus.pass,
      permissions == null || permissions.isEmpty
          ? 'Ausente. Restrinja câmera, microfone, geolocalização etc.'
          : 'Presente.',
      weight: 5,
      value: permissions,
    );

    final coop = headers['cross-origin-opener-policy'];
    add(
      'Cross-Origin-Opener-Policy',
      (coop ?? '').toLowerCase().contains('same-origin')
          ? HeaderStatus.pass
          : HeaderStatus.warn,
      (coop ?? '').toLowerCase().contains('same-origin')
          ? 'same-origin ativo.'
          : 'Ausente ou não restritivo.',
      weight: 5,
      value: coop,
    );

    final corp = headers['cross-origin-resource-policy'];
    add(
      'Cross-Origin-Resource-Policy',
      (corp ?? '').toLowerCase().contains('same-origin') ||
              (corp ?? '').toLowerCase().contains('same-site')
          ? HeaderStatus.pass
          : HeaderStatus.warn,
      (corp ?? '').isEmpty
          ? 'Ausente. Considere same-origin ou same-site.'
          : 'Valor atual: $corp.',
      weight: 5,
      value: corp,
    );

    final coep = headers['cross-origin-embedder-policy'];
    add(
      'Cross-Origin-Embedder-Policy',
      (coep ?? '').toLowerCase().contains('require-corp') ||
              (coep ?? '').toLowerCase().contains('credentialless')
          ? HeaderStatus.pass
          : HeaderStatus.info,
      (coep ?? '').isEmpty
          ? 'Opcional; necessário para recursos cross-origin isolados.'
          : 'Valor atual: $coep.',
      weight: 5,
      value: coep,
    );

    final server = headers['server'];
    final powered = headers['x-powered-by'];
    final leaks = [
      if (server != null && server.isNotEmpty) 'Server: $server',
      if (powered != null && powered.isNotEmpty) 'X-Powered-By: $powered',
    ];
    add(
      'Divulgação de tecnologia',
      leaks.isEmpty ? HeaderStatus.pass : HeaderStatus.warn,
      leaks.isEmpty
          ? 'Sem banners de servidor/framework expostos.'
          : 'Cabeçalhos que revelam stack: ${leaks.join(' · ')}.',
      weight: 5,
      value: leaks.isEmpty ? null : leaks.join(' · '),
    );

    final cookies = result.headers.entries
        .where((entry) => entry.key.toLowerCase() == 'set-cookie')
        .expand((entry) => entry.value)
        .toList();
    if (cookies.isNotEmpty) {
      final insecure = cookies.where((cookie) {
        final lower = cookie.toLowerCase();
        return !lower.contains('secure') ||
            !lower.contains('httponly') ||
            !lower.contains('samesite');
      }).length;
      add(
        'Cookies',
        insecure == 0 ? HeaderStatus.pass : HeaderStatus.warn,
        insecure == 0
            ? 'Cookies com Secure, HttpOnly e SameSite.'
            : '$insecure cookie(s) sem Secure, HttpOnly ou SameSite.',
        weight: 10,
        value: '${cookies.length} cookie(s)',
      );
    } else {
      add(
        'Cookies',
        HeaderStatus.info,
        'Nenhum Set-Cookie nesta resposta.',
        weight: 10,
      );
    }

    final score = max == 0 ? 0 : ((earned / max) * 100).round();
    final grade = score >= 90
        ? 'A'
        : score >= 75
        ? 'B'
        : score >= 60
        ? 'C'
        : score >= 40
        ? 'D'
        : 'F';

    return SecurityHeadersReport(
      url: result.url,
      finalUrl: result.finalUrl,
      statusCode: result.statusCode,
      score: score,
      grade: grade,
      findings: findings,
    );
  }
}
