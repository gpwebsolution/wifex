import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../shared/widgets/section_header.dart';
import '../../shared/widgets/tab_header.dart';
import '../../shared/widgets/wifex_backdrop.dart';
import '../../shared/widgets/wifex_card.dart';

class _Tool {
  const _Tool({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.route,
    required this.color,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final String route;
  final Color color;
}

class ToolsPage extends StatelessWidget {
  const ToolsPage({super.key});

  static const List<_Tool> _diagnostics = [
    _Tool(
      title: 'Ping',
      subtitle: 'Latência, jitter e perda',
      icon: Icons.network_ping_rounded,
      route: '/ping',
      color: AppColors.cyan,
    ),
    _Tool(
      title: 'Traceroute',
      subtitle: 'Rota até o destino',
      icon: Icons.route_rounded,
      route: '/traceroute',
      color: AppColors.info,
    ),
    _Tool(
      title: 'DNS Lookup',
      subtitle: 'A, AAAA, MX, TXT, NS',
      icon: Icons.dns_rounded,
      route: '/dns',
      color: AppColors.success,
    ),
    _Tool(
      title: 'HTTP Test',
      subtitle: 'Status e tempo de resposta',
      icon: Icons.http_rounded,
      route: '/http',
      color: AppColors.warning,
    ),
  ];

  static const List<_Tool> _discovery = [
    _Tool(
      title: 'IP Checker',
      subtitle: 'IP local, público e gateway',
      icon: Icons.public_rounded,
      route: '/ip',
      color: AppColors.cyan,
    ),
    _Tool(
      title: 'Port Scanner',
      subtitle: 'TCP em hosts autorizados',
      icon: Icons.door_front_door_outlined,
      route: '/ports',
      color: AppColors.warning,
    ),
    _Tool(
      title: 'Subnet Calculator',
      subtitle: 'CIDR, máscara e hosts',
      icon: Icons.calculate_rounded,
      route: '/subnet',
      color: AppColors.info,
    ),
  ];

  static const List<_Tool> _lab = [
    _Tool(
      title: 'Speed Test',
      subtitle: 'Download, upload e latência',
      icon: Icons.speed_rounded,
      route: '/speedtest',
      color: AppColors.success,
    ),
    _Tool(
      title: 'Signal Mapper',
      subtitle: 'Mapa de calor de sinal',
      icon: Icons.map_rounded,
      route: '/mapper',
      color: AppColors.cyan,
    ),
    _Tool(
      title: 'Network Monitor',
      subtitle: 'Monitoramento em tempo real',
      icon: Icons.monitor_heart_outlined,
      route: '/monitor',
      color: AppColors.danger,
    ),
  ];

  static const List<_Tool> _offensive = [
    _Tool(
      title: 'TLS Inspector',
      subtitle: 'Certificado, validade e cadeia',
      icon: Icons.verified_user_outlined,
      route: '/tls',
      color: AppColors.cyan,
    ),
    _Tool(
      title: 'Security Headers',
      subtitle: 'CSP, HSTS e proteções HTTP',
      icon: Icons.shield_outlined,
      route: '/headers',
      color: AppColors.success,
    ),
    _Tool(
      title: 'DNS Recon',
      subtitle: 'MX, TXT, SPF e DMARC',
      icon: Icons.travel_explore_rounded,
      route: '/dnsrecon',
      color: AppColors.info,
    ),
    _Tool(
      title: 'Hash Toolkit',
      subtitle: 'MD5, SHA-1, SHA-2 e identificação',
      icon: Icons.tag_rounded,
      route: '/hash',
      color: AppColors.warning,
    ),
    _Tool(
      title: 'JWT Inspector',
      subtitle: 'Header, payload e riscos',
      icon: Icons.badge_outlined,
      route: '/jwt',
      color: AppColors.primary,
    ),
    _Tool(
      title: 'Password Lab',
      subtitle: 'Entropia e tempo de quebra',
      icon: Icons.password_rounded,
      route: '/password',
      color: AppColors.cyan,
    ),
    _Tool(
      title: 'CVE Lookup',
      subtitle: 'NVD, CVSS e referências',
      icon: Icons.bug_report_outlined,
      route: '/cve',
      color: AppColors.danger,
    ),
    _Tool(
      title: 'RDAP / WHOIS',
      subtitle: 'Registro de domínio e IP',
      icon: Icons.public_rounded,
      route: '/rdap',
      color: AppColors.info,
    ),
  ];

  static const List<_Tool> _management = [
    _Tool(
      title: 'Router Assistant',
      subtitle: 'Boas práticas para o roteador',
      icon: Icons.router_rounded,
      route: '/router',
      color: AppColors.info,
    ),
    _Tool(
      title: 'Histórico',
      subtitle: 'Análises e resultados salvos',
      icon: Icons.history_rounded,
      route: '/history',
      color: AppColors.warning,
    ),
    _Tool(
      title: 'Relatórios PDF',
      subtitle: 'Documento técnico WIFEX',
      icon: Icons.picture_as_pdf_rounded,
      route: '/reports',
      color: AppColors.danger,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return WifexBackdrop(
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 36),
          children: [
            const TabHeader(
              eyebrow: 'WIFEX · TOOLKIT',
              title: 'Network Tools',
              subtitle: 'Diagnóstico, descoberta, ofensiva e laboratório',
            ),
            const SizedBox(height: 18),
            _ToolSection(title: 'Diagnóstico', tools: _diagnostics),
            const SizedBox(height: 18),
            _ToolSection(title: 'Descoberta', tools: _discovery),
            const SizedBox(height: 18),
            _ToolSection(title: 'Ofensiva autorizada', tools: _offensive),
            const SizedBox(height: 18),
            _ToolSection(title: 'Laboratório', tools: _lab),
            const SizedBox(height: 18),
            _ToolSection(title: 'Gestão', tools: _management),
            const SizedBox(height: 20),
            const WifexCard(
              padding: EdgeInsets.all(14),
              child: Row(
                children: [
                  Icon(
                    Icons.security_rounded,
                    size: 16,
                    color: AppColors.warning,
                  ),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Ferramentas ativas e de reconhecimento (ping, '
                      'traceroute, portas, DNS, TLS e headers) devem ser usadas '
                      'somente em hosts e redes autorizados.',
                      style: TextStyle(
                        fontSize: 10.5,
                        height: 1.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ToolSection extends StatelessWidget {
  const _ToolSection({required this.title, required this.tools});

  final String title;
  final List<_Tool> tools;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(title: title),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: tools.length,
          gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 2,
            mainAxisSpacing: 9,
            crossAxisSpacing: 9,
            childAspectRatio: 1.22,
          ),
          itemBuilder: (context, index) {
            final tool = tools[index];
            return WifexCard(
              onTap: () => context.push(tool.route),
              padding: const EdgeInsets.all(13),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: tool.color.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: tool.color.withValues(alpha: 0.25),
                      ),
                    ),
                    child: Icon(tool.icon, size: 17, color: tool.color),
                  ),
                  const Spacer(),
                  Text(
                    tool.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    tool.subtitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 9.5,
                      height: 1.35,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ],
    );
  }
}
