import '../../../shared/models/lan_device.dart';
import '../../../shared/models/network_models.dart';
import '../../../shared/models/security_models.dart';
import '../../../shared/models/wifi_network.dart';

class SecurityAnalyzer {
  const SecurityAnalyzer();

  SecurityAudit analyze({
    required WifiNetwork network,
    ConnectionSnapshot? connection,
    List<LanDevice> devices = const [],
    GatewayProbeResult? gatewayProbe,
    List<WifiNetwork> nearbyNetworks = const [],
  }) {
    final issues = <SecurityIssue>[];

    void addIssue({
      required String id,
      required String title,
      required String description,
      required SecuritySeverity severity,
      required String evidence,
      required String consequences,
      required String recommendation,
      required int penalty,
    }) {
      issues.add(
        SecurityIssue(
          id: id,
          title: title,
          description: description,
          severity: severity,
          evidence: evidence,
          consequences: consequences,
          recommendation: recommendation,
          penalty: penalty,
        ),
      );
    }

    switch (network.security) {
      case WifiSecurity.open:
        addIssue(
          id: 'open-network',
          title: 'Rede sem autenticação',
          description:
              'A rede não exige senha ou autenticação. Qualquer dispositivo ao '
              'alcance pode associar-se a ela.',
          severity: SecuritySeverity.critical,
          evidence: network.capabilities.isEmpty
              ? 'Capabilities reportadas pelo Android: não disponíveis.'
              : 'Capabilities: ${network.capabilities}',
          consequences:
              'O tráfego pode ser interceptado ou modificado por terceiros na '
              'mesma rede. Credenciais e dados sensíveis ficam expostos.',
          recommendation:
              'Ative WPA2-AES ou WPA3 no roteador e utilize uma senha forte. '
              'Evite usar serviços sensíveis nesta rede.',
          penalty: 45,
        );
      case WifiSecurity.wep:
        addIssue(
          id: 'wep',
          title: 'WEP habilitado',
          description: 'WEP é um protocolo obsoleto com falhas criptográficas conhecidas.',
          severity: SecuritySeverity.critical,
          evidence: network.capabilities.isEmpty
              ? 'O Android reportou segurança WEP.'
              : 'Capabilities: ${network.capabilities}',
          consequences:
              'A chave WEP pode ser recuperada com ferramentas conhecidas e o '
              'tráfego pode ser descriptografado.',
          recommendation:
              'Substitua WEP por WPA2-AES ou WPA3 imediatamente. Atualize o '
              'firmware do roteador se WPA2 não estiver disponível.',
          penalty: 40,
        );
      case WifiSecurity.wpa:
        addIssue(
          id: 'wpa',
          title: 'WPA original (TKIP)',
          description:
              'O WPA original utiliza TKIP, considerado obsoleto e vulnerável a '
              'ataques conhecidos.',
          severity: SecuritySeverity.high,
          evidence: network.capabilities.isEmpty
              ? 'O Android reportou WPA.'
              : 'Capabilities: ${network.capabilities}',
          consequences:
              'Maior risco de quebra de chave e interceptação em comparação com '
              'WPA2-AES/WPA3.',
          recommendation:
              'Configure WPA2-AES (CCMP) ou WPA3. Desative TKIP e modos mistos '
              'legados quando possível.',
          penalty: 28,
        );
      case WifiSecurity.wpa2:
        addIssue(
          id: 'wpa2-only',
          title: 'WPA2 sem WPA3',
          description:
              'A rede usa WPA2. É uma configuração segura quando utiliza AES, '
              'mas WPA3 oferece proteções adicionais.',
          severity: SecuritySeverity.info,
          evidence: network.capabilities.isEmpty
              ? 'O Android reportou WPA2.'
              : 'Capabilities: ${network.capabilities}',
          consequences:
              'WPA2-AES continua adequado para a maioria dos cenários, porém '
              'não possui as proteções de WPA3 contra ataques de dicionário '
              'offline.',
          recommendation:
              'Se o roteador suportar, habilite WPA3 ou o modo WPA2/WPA3 '
              'transitório. Mantenha AES/CCMP e desative TKIP.',
          penalty: 0,
        );
      case WifiSecurity.wpa2Wpa3:
      case WifiSecurity.wpa3:
      case WifiSecurity.enterprise:
        break;
      case WifiSecurity.owe:
        addIssue(
          id: 'owe',
          title: 'Rede aberta aprimorada (OWE)',
          description:
              'A rede não exige senha, mas utiliza Opportunistic Wireless '
              'Encryption para proteger o tráfego.',
          severity: SecuritySeverity.info,
          evidence: network.capabilities.isEmpty
              ? 'O Android reportou OWE.'
              : 'Capabilities: ${network.capabilities}',
          consequences:
              'O tráfego é criptografado, mas não há autenticação de usuário; '
              'redes maliciosas ainda podem se passar pelo SSID.',
          recommendation:
              'Verifique o BSSID e o certificado do portal cativo. Para uso '
              'corporativo, prefira WPA2-Enterprise ou WPA3-Enterprise.',
          penalty: 0,
        );
      case WifiSecurity.unknown:
        addIssue(
          id: 'unknown-security',
          title: 'Segurança não identificada',
          description:
              'O Android não retornou informações suficientes para classificar '
              'o protocolo de segurança desta rede.',
          severity: SecuritySeverity.medium,
          evidence: network.capabilities.isEmpty
              ? 'Capabilities vazias.'
              : 'Capabilities: ${network.capabilities}',
          consequences:
              'Não é possível confirmar se a rede utiliza criptografia forte.',
          recommendation:
              'Confira a configuração de segurança no painel do roteador e '
              'prefira WPA2-AES ou WPA3.',
          penalty: 10,
        );
    }

    if (network.capabilities.toUpperCase().contains('WPS')) {
      addIssue(
        id: 'wps',
        title: 'WPS anunciado',
        description:
            'O ponto de acesso anuncia Wi-Fi Protected Setup (WPS). O método '
            'PIN possui histórico de vulnerabilidades.',
        severity: SecuritySeverity.medium,
        evidence: 'Capabilities: ${network.capabilities}',
        consequences:
            'Se o WPS por PIN estiver ativo, um atacante próximo pode tentar '
            'descobrir a credencial da rede.',
        recommendation:
            'Desative o WPS no painel do roteador, especialmente o modo PIN. '
            'Prefira configuração manual de clientes.',
        penalty: 14,
      );
    }

    final dnsServers = connection?.dnsServers ?? const <String>[];
    if (dnsServers.isEmpty) {
      addIssue(
        id: 'dns-unavailable',
        title: 'DNS não identificado',
        description:
            'O Android não informou os servidores DNS utilizados pela conexão.',
        severity: SecuritySeverity.medium,
        evidence: 'Lista de DNS retornada pela interface: vazia.',
        consequences:
            'Não é possível avaliar se as consultas DNS são encaminhadas para '
            'um resolvedor confiável.',
        recommendation:
            'Verifique a configuração de DNS no roteador ou configure DNS '
            'privado (DoT/DoH) nas opções do Android.',
        penalty: 8,
      );
    } else {
      const publicResolvers = {
        '1.1.1.1',
        '1.0.0.1',
        '8.8.8.8',
        '8.8.4.4',
        '9.9.9.9',
        '149.112.112.112',
        '208.67.222.222',
        '208.67.220.220',
      };
      final usesPublic = dnsServers.any(publicResolvers.contains);
      addIssue(
        id: 'dns-transport',
        title: 'Transporte DNS não verificável',
        description: usesPublic
            ? 'A conexão utiliza um resolvedor DNS público. O Android pode '
                  'cifrar essas consultas com DNS privado, mas o WIFEX não '
                  'consegue confirmar o transporte.'
            : 'A conexão utiliza resolvedores DNS locais/do provedor. O WIFEX '
                  'não consegue confirmar se as consultas são criptografadas.',
        severity: SecuritySeverity.info,
        evidence: 'DNS: ${dnsServers.join(', ')}',
        consequences:
            'Consultas DNS em texto claro podem ser observadas ou modificadas '
            'por intermediários na rede.',
        recommendation:
            'Ative DNS privado (DoT) no Android ou utilize DoH em aplicativos '
            'compatíveis. Prefira resolvedores confiáveis.',
        penalty: 0,
      );
    }

    if (gatewayProbe != null) {
      final ports = gatewayProbe.openPorts;
      if (ports.contains(23)) {
        addIssue(
          id: 'gateway-telnet',
          title: 'Telnet exposto no gateway',
          description:
              'A porta 23/TCP (Telnet) respondeu no gateway. Telnet transmite '
              'credenciais sem criptografia.',
          severity: SecuritySeverity.critical,
          evidence:
              'TCP 23 aberta em ${gatewayProbe.gateway} (verificação autorizada).',
          consequences:
              'Credenciais administrativas podem ser capturadas por quem '
              'observa o tráfego da rede.',
          recommendation:
              'Desative Telnet no roteador e utilize SSH ou a interface HTTPS '
              'local. Atualize o firmware.',
          penalty: 22,
        );
      }
      if (ports.contains(21)) {
        addIssue(
          id: 'gateway-ftp',
          title: 'FTP exposto no gateway',
          description:
              'A porta 21/TCP (FTP) respondeu no gateway. FTP não criptografa '
              'credenciais nem dados.',
          severity: SecuritySeverity.high,
          evidence:
              'TCP 21 aberta em ${gatewayProbe.gateway} (verificação autorizada).',
          consequences:
              'Arquivos e credenciais podem ser interceptados ou acessados '
              'indevidamente.',
          recommendation:
              'Desative o servidor FTP se não for necessário. Caso precise, '
              'utilize SFTP/FTPS e restrinja o acesso à LAN.',
          penalty: 16,
        );
      }
      if (ports.contains(7547)) {
        addIssue(
          id: 'gateway-tr069',
          title: 'TR-069 exposto',
          description:
              'A porta 7547/TCP (TR-069/CWMP) respondeu no gateway. Este '
              'protocolo permite gerenciamento remoto pelo provedor.',
          severity: SecuritySeverity.high,
          evidence:
              'TCP 7547 aberta em ${gatewayProbe.gateway} (verificação autorizada).',
          consequences:
              'Se mal configurado, pode permitir alterações remotas na '
              'configuração do roteador.',
          recommendation:
              'Verifique com o provedor se o TR-069 é necessário. Restrinja o '
              'acesso e mantenha o firmware atualizado.',
          penalty: 12,
        );
      }
      if (ports.contains(80)) {
        addIssue(
          id: 'gateway-http',
          title: 'Painel administrativo em HTTP',
          description:
              'A porta 80/TCP respondeu no gateway. Interfaces administrativas '
              'em HTTP não protegem credenciais em trânsito.',
          severity: SecuritySeverity.medium,
          evidence:
              'TCP 80 aberta em ${gatewayProbe.gateway} (verificação autorizada).',
          consequences:
              'A senha do painel pode ser observada por terceiros na rede '
              'local durante o login.',
          recommendation:
              'Acesse o painel por HTTPS, se disponível, e desative a '
              'administração remota via HTTP.',
          penalty: 8,
        );
      }
      if (ports.contains(22)) {
        addIssue(
          id: 'gateway-ssh',
          title: 'SSH exposto no gateway',
          description:
              'A porta 22/TCP (SSH) respondeu no gateway. SSH é criptografado, '
              'mas amplia a superfície de ataque administrativa.',
          severity: SecuritySeverity.low,
          evidence:
              'TCP 22 aberta em ${gatewayProbe.gateway} (verificação autorizada).',
          consequences:
              'Tentativas de força bruta ou exploração de versões antigas do '
              'servidor SSH podem ocorrer.',
          recommendation:
              'Desative SSH se não for necessário, use chaves em vez de senhas e '
              'restrinja o acesso à LAN.',
          penalty: 4,
        );
      }
    }

    final unknownDevices = devices
        .where((device) => !device.isKnown && device.isOnline)
        .length;
    if (unknownDevices > 0) {
      addIssue(
        id: 'unknown-devices',
        title: 'Dispositivos desconhecidos na rede',
        description:
            'O scanner encontrou dispositivos que ainda não foram marcados como '
            'conhecidos.',
        severity: SecuritySeverity.medium,
        evidence: '$unknownDevices dispositivo(s) desconhecido(s) online.',
        consequences:
            'Dispositivos não reconhecidos podem indicar acesso indevido ou '
            'equipamentos IoT sem inventário.',
        recommendation:
            'Revise a lista de dispositivos, identifique cada um e remova '
            'acessos não autorizados. Marque os confiáveis como conhecidos.',
        penalty: 8,
      );
    }

    final openNearby = nearbyNetworks
        .where((item) => item.security.isOpen)
        .length;
    if (openNearby > 0) {
      addIssue(
        id: 'nearby-open',
        title: 'Redes abertas no ambiente',
        description:
            'Foram identificadas redes sem autenticação nas proximidades.',
        severity: SecuritySeverity.info,
        evidence: '$openNearby rede(s) aberta(s) na última varredura.',
        consequences:
            'Dispositivos podem se conectar automaticamente a redes abertas '
            'com o mesmo nome (evil twin).',
        recommendation:
            'Desative a conexão automática a redes abertas e remova perfis de '
            'redes públicas que não utiliza mais.',
        penalty: 0,
      );
    }

    issues.sort((a, b) {
      final severity = _severityRank(a.severity)
          .compareTo(_severityRank(b.severity));
      if (severity != 0) return severity;
      return b.penalty.compareTo(a.penalty);
    });

    final totalPenalty = issues.fold<int>(
      0,
      (sum, issue) => sum + issue.penalty,
    );
    final score = (100 - totalPenalty).clamp(0, 100);
    final grade = SecurityGrade.fromScore(score);
    final recommendations = <String>[];
    for (final issue in issues) {
      if (!recommendations.contains(issue.recommendation)) {
        recommendations.add(issue.recommendation);
      }
    }
    for (final general in const [
      'Mantenha o firmware do roteador atualizado e acompanhe avisos do fabricante.',
      'Altere senhas padrão de administração e use credenciais únicas.',
      'Desative WPS, Telnet, FTP e administração remota quando não forem necessários.',
      'Segmente dispositivos IoT em uma rede de convidados sempre que possível.',
      'Prefira DNS privado (DoT/DoH) para reduzir exposição das consultas.',
    ]) {
      if (!recommendations.contains(general)) recommendations.add(general);
    }

    final summary = switch (grade.key) {
      'excellent' =>
        'A configuração observada segue boas práticas. Mantenha atualizações e '
            'monitore dispositivos desconhecidos.',
      'good' =>
        'A rede é razoavelmente segura, mas há pontos de melhoria que reduzem '
            'a exposição.',
      'attention' =>
        'A rede apresenta configurações que merecem atenção. Corrija os pontos '
            'de maior risco antes de transmitir dados sensíveis.',
      _ =>
        'A rede apresenta riscos críticos. Evite dados sensíveis até corrigir '
            'as configurações indicadas.',
    };

    return SecurityAudit(
      score: score,
      grade: grade,
      issues: issues,
      recommendations: recommendations,
      networkSsid: network.displaySsid,
      createdAt: DateTime.now(),
      gatewayScanPerformed: gatewayProbe != null,
      unknownDevices: unknownDevices,
      summary: summary,
    );
  }

  int _severityRank(SecuritySeverity severity) {
    switch (severity) {
      case SecuritySeverity.critical:
        return 0;
      case SecuritySeverity.high:
        return 1;
      case SecuritySeverity.medium:
        return 2;
      case SecuritySeverity.low:
        return 3;
      case SecuritySeverity.info:
        return 4;
    }
  }
}
