import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../shared/models/security_models.dart';
import '../../shared/widgets/app_chip.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/metric_row.dart';
import '../../shared/widgets/risk_badge.dart';
import '../../shared/widgets/section_header.dart';
import '../../shared/widgets/security_score_gauge.dart';
import '../../shared/widgets/tool_page_scaffold.dart';
import '../../shared/widgets/wifex_card.dart';
import '../wifi_scanner/wifi_scanner_controller.dart';
import 'security_controller.dart';

class SecurityPage extends ConsumerStatefulWidget {
  const SecurityPage({super.key});

  @override
  ConsumerState<SecurityPage> createState() => _SecurityPageState();
}

class _SecurityPageState extends ConsumerState<SecurityPage> {
  bool _authorized = false;

  Future<void> _runAudit({required bool probeGateway}) async {
    if (!_authorized) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Confirme que você tem autorização para auditar esta rede.',
          ),
        ),
      );
      return;
    }

    if (probeGateway) {
      final gateway = ref.read(securityControllerProvider).audit?.networkSsid;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: const Text('Verificar portas do gateway'),
          content: Text(
            'O WIFEX fará conexões TCP de leitura em '
            '${SecurityController.gatewayProbePorts.length} portas do gateway '
            'da rede${gateway == null ? '' : ' "$gateway"'}. '
            'Isso pode gerar registros no roteador. Confirme apenas se você '
            'administra ou possui autorização explícita sobre esta rede.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Autorizo a verificação'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
    }

    if (!mounted) return;
    await ref
        .read(securityControllerProvider.notifier)
        .analyze(probeGateway: probeGateway);
  }

  @override
  Widget build(BuildContext context) {
    final security = ref.watch(securityControllerProvider);
    final scanner = ref.watch(wifiScannerProvider);
    final audit = security.audit;

    return ToolPageScaffold(
      title: 'Security Analyzer',
      subtitle: 'Auditoria defensiva da rede',
      icon: Icons.shield_outlined,
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 14),
          child: StatusPill(
            label: audit?.gatewayScanPerformed == true ? 'Ativo' : 'Passivo',
            color: audit?.gatewayScanPerformed == true
                ? AppColors.warning
                : AppColors.success,
          ),
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          WifexCard(
            gradient: AppColors.heroGradient,
            borderColor: AppColors.primary.withValues(alpha: 0.28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: AppColors.primary.withValues(alpha: 0.35),
                        ),
                      ),
                      child: const Icon(
                        Icons.verified_user_outlined,
                        color: AppColors.cyan,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Auditoria defensiva',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          SizedBox(height: 3),
                          Text(
                            'Analisa configuração Wi-Fi, DNS, dispositivos e, '
                            'opcionalmente, portas do gateway.',
                            style: TextStyle(
                              fontSize: 10.5,
                              height: 1.4,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                CheckboxListTile(
                  value: _authorized,
                  onChanged: (value) =>
                      setState(() => _authorized = value ?? false),
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  activeColor: AppColors.cyan,
                  checkColor: AppColors.background,
                  dense: true,
                  title: const Text(
                    'Tenho autorização para auditar esta rede',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  subtitle: const Text(
                    'Use apenas em redes próprias ou com permissão explícita. '
                    'A análise passiva lê dados que o Android já expõe.',
                    style: TextStyle(
                      fontSize: 10,
                      height: 1.4,
                      color: AppColors.textMuted,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: security.loading
                            ? null
                            : () => _runAudit(probeGateway: false),
                        icon: security.loading
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.radar_rounded, size: 18),
                        label: const Text('Auditar rede'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: security.loading
                            ? null
                            : () => _runAudit(probeGateway: true),
                        icon: const Icon(Icons.lan_outlined, size: 18),
                        label: const Text('Auditar gateway'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          _NetworkContextCard(scanner: scanner, audit: audit),
          if (security.loading) ...[
            const SizedBox(height: 12),
            const LinearProgressIndicator(minHeight: 2),
            const SizedBox(height: 8),
            const Text(
              'Coletando dados e calculando o score...',
              style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
            ),
          ],
          if (security.error != null) ...[
            const SizedBox(height: 12),
            InfoNote(
              title: 'Não foi possível concluir a auditoria',
              text: security.error!,
              icon: Icons.error_outline_rounded,
              color: AppColors.danger,
            ),
          ],
          const SizedBox(height: 16),
          if (audit == null)
            EmptyState(
              icon: Icons.security_rounded,
              title: 'Nenhuma auditoria executada',
              message:
                  'Execute uma auditoria para receber um score, '
                  'identificar riscos e obter recomendações priorizadas. '
                  'O resultado é salvo automaticamente no histórico.',
              action: TextButton.icon(
                onPressed: scanner.networks.isEmpty
                    ? () => ref.read(wifiScannerProvider.notifier).refresh()
                    : null,
                icon: const Icon(Icons.wifi_find_rounded, size: 17),
                label: const Text('Atualizar varredura Wi-Fi'),
              ),
            )
          else ...[
            _ScoreCard(audit: audit),
            if (security.probe != null) ...[
              const SizedBox(height: 12),
              _GatewayProbeCard(probe: security.probe!),
            ],
            const SizedBox(height: 18),
            SectionHeader(
              title: 'Achados',
              subtitle:
                  '${audit.issues.length} item(ns) avaliado(s) por '
                  'severidade e impacto',
              trailing: Text(
                '${audit.criticalCount} crítico(s) · ${audit.highCount} alto(s)',
                style: const TextStyle(
                  fontSize: 9.5,
                  color: AppColors.textMuted,
                ),
              ),
            ),
            if (audit.issues.isEmpty)
              const InfoNote(
                text:
                    'Nenhum problema foi identificado com os dados '
                    'disponíveis. Isso não substitui uma auditoria completa do '
                    'roteador e dos dispositivos.',
                icon: Icons.check_circle_outline_rounded,
                color: AppColors.success,
              )
            else
              ClipRRect(
                borderRadius: BorderRadius.circular(20),
                child: WifexCard(
                  padding: EdgeInsets.zero,
                  child: Theme(
                    data: Theme.of(context)
                        .copyWith(dividerColor: Colors.transparent),
                    child: Column(
                      children: [
                        for (
                          var index = 0;
                          index < audit.issues.length;
                          index++
                        ) ...[
                          _IssueTile(issue: audit.issues[index]),
                          if (index < audit.issues.length - 1)
                            const Divider(height: 1, indent: 16, endIndent: 16),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 18),
            const SectionHeader(
              title: 'Recomendações',
              subtitle: 'Ações priorizadas para reduzir a exposição',
            ),
            _RecommendationsCard(recommendations: audit.recommendations),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => context.push('/reports'),
                    icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                    label: const Text('Gerar relatório'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () =>
                        ref.read(wifiScannerProvider.notifier).refresh(),
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text('Atualizar redes'),
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 18),
          const InfoNote(
            title: 'Limites e ética',
            text:
                'O WIFEX não quebra senhas, não desautentica clientes e não '
                'captura credenciais. A verificação do gateway usa apenas '
                'conexões TCP para identificar serviços expostos. Resultados '
                'são estimativas baseadas no que o Android expõe; não '
                'substituem uma auditoria profissional.',
            icon: Icons.gavel_outlined,
            color: AppColors.warning,
          ),
        ],
      ),
    );
  }
}

class _NetworkContextCard extends StatelessWidget {
  const _NetworkContextCard({required this.scanner, required this.audit});

  final WifiScannerState scanner;
  final SecurityAudit? audit;

  @override
  Widget build(BuildContext context) {
    if (scanner.networks.isEmpty) {
      return InfoNote(
        title: 'Varredura Wi-Fi necessária',
        text:
            scanner.error ??
            'Nenhuma rede carregada. Execute o Wi-Fi Scanner para que a '
                'auditoria possa identificar a rede conectada e suas '
                'capabilities de segurança.',
        icon: Icons.wifi_off_rounded,
        color: AppColors.warning,
      );
    }

    final connected = scanner.networks.where((e) => e.isConnected).toList();
    final target = connected.isNotEmpty
        ? connected.first
        : scanner.networks.first;
    return WifexCard(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      child: Column(
        children: [
          MetricRow(
            label: 'Rede analisada',
            value: audit?.networkSsid ?? target.displaySsid,
            icon: Icons.wifi_rounded,
            valueColor: AppColors.cyan,
          ),
          MetricRow(
            label: 'Segurança anunciada',
            value: target.security.label,
            icon: Icons.lock_outline_rounded,
            valueColor: target.security.isSecure
                ? AppColors.success
                : target.security.isLegacy
                ? AppColors.danger
                : AppColors.warning,
          ),
          MetricRow(
            label: 'Sinal / banda',
            value: '${target.rssi} dBm · ${target.bandShort}',
            icon: Icons.signal_cellular_alt_rounded,
          ),
          MetricRow(
            label: 'Redes visíveis',
            value: '${scanner.networks.length}',
            icon: Icons.wifi_find_rounded,
            showDivider: false,
          ),
        ],
      ),
    );
  }
}

class _ScoreCard extends StatelessWidget {
  const _ScoreCard({required this.audit});

  final SecurityAudit audit;

  @override
  Widget build(BuildContext context) {
    return WifexCard(
      gradient: AppColors.heroGradient,
      borderColor: AppColors.primary.withValues(alpha: 0.25),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              SecurityScoreGauge(
                score: audit.score,
                grade: audit.grade,
                size: 148,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      audit.networkSsid,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Avaliada em ${Formatters.dateTime(audit.createdAt)}',
                      style: const TextStyle(
                        fontSize: 9.5,
                        color: AppColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        _CountChip(
                          label: 'Críticos',
                          value: audit.criticalCount,
                          color: AppColors.danger,
                        ),
                        _CountChip(
                          label: 'Altos',
                          value: audit.highCount,
                          color: const Color(0xFFFF7043),
                        ),
                        _CountChip(
                          label: 'Desconhecidos',
                          value: audit.unknownDevices,
                          color: AppColors.warning,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            audit.summary,
            style: const TextStyle(
              fontSize: 11.5,
              height: 1.5,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(
                audit.gatewayScanPerformed
                    ? Icons.check_circle_outline_rounded
                    : Icons.info_outline_rounded,
                size: 14,
                color: audit.gatewayScanPerformed
                    ? AppColors.success
                    : AppColors.textMuted,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  audit.gatewayScanPerformed
                      ? 'Gateway verificado por TCP connect autorizado.'
                      : 'Análise passiva. Use "Auditar gateway" para verificar '
                            'serviços expostos.',
                  style: const TextStyle(
                    fontSize: 9.5,
                    height: 1.4,
                    color: AppColors.textMuted,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CountChip extends StatelessWidget {
  const _CountChip({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final int value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$value',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: color,
            ),
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: const TextStyle(
              fontSize: 8.5,
              fontWeight: FontWeight.w600,
              color: AppColors.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}

class _GatewayProbeCard extends StatelessWidget {
  const _GatewayProbeCard({required this.probe});

  final GatewayProbeResult probe;

  @override
  Widget build(BuildContext context) {
    final open = probe.openPorts;
    return WifexCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.router_outlined,
                size: 16,
                color: AppColors.cyan,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Gateway ${probe.gateway}',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              StatusPill(
                label: '${open.length} aberta(s)',
                color: open.isEmpty ? AppColors.success : AppColors.warning,
                showDot: false,
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (open.isEmpty)
            const Text(
              'Nenhuma das 9 portas administrativas verificadas respondeu. '
              'Isso não garante que o roteador esteja livre de serviços '
              'expostos em outras portas.',
              style: TextStyle(
                fontSize: 10.5,
                height: 1.5,
                color: AppColors.textSecondary,
              ),
            )
          else
            Wrap(
              spacing: 7,
              runSpacing: 7,
              children: [
                for (final port in open)
                  AppChip(
                    label: '$port · ${_serviceName(port)}',
                    icon: Icons.lan_outlined,
                    accent: port == 23 || port == 21
                        ? AppColors.danger
                        : AppColors.warning,
                  ),
              ],
            ),
        ],
      ),
    );
  }

  String _serviceName(int port) {
    switch (port) {
      case 21:
        return 'FTP';
      case 22:
        return 'SSH';
      case 23:
        return 'Telnet';
      case 53:
        return 'DNS';
      case 80:
        return 'HTTP';
      case 443:
        return 'HTTPS';
      case 7547:
        return 'TR-069';
      case 8080:
        return 'HTTP-Alt';
      case 8443:
        return 'HTTPS-Alt';
      default:
        return 'TCP';
    }
  }
}

class _IssueTile extends StatelessWidget {
  const _IssueTile({required this.issue});

  final SecurityIssue issue;

  @override
  Widget build(BuildContext context) {
    final color = AppColors.riskColor(issue.severity.key);
    return ExpansionTile(
      tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 2),
      childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
      shape: const Border(),
      collapsedShape: const Border(),
      iconColor: AppColors.textSecondary,
      collapsedIconColor: AppColors.textMuted,
      leading: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withValues(alpha: 0.28)),
        ),
        child: Icon(
          issue.severity == SecuritySeverity.info
              ? Icons.info_outline_rounded
              : Icons.warning_amber_rounded,
          size: 17,
          color: color,
        ),
      ),
      title: Row(
        children: [
          Expanded(
            child: Text(
              issue.title,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          const SizedBox(width: 8),
          RiskBadge(severity: issue.severity, compact: true),
        ],
      ),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Text(
          issue.description,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 10.5,
            height: 1.4,
            color: AppColors.textMuted,
          ),
        ),
      ),
      children: [
        _IssueDetail(
          label: 'Evidência',
          text: issue.evidence,
          color: AppColors.textSecondary,
        ),
        const SizedBox(height: 10),
        _IssueDetail(
          label: 'Consequências',
          text: issue.consequences,
          color: AppColors.textSecondary,
        ),
        const SizedBox(height: 10),
        _IssueDetail(
          label: 'Recomendação',
          text: issue.recommendation,
          color: AppColors.cyan,
        ),
      ],
    );
  }
}

class _IssueDetail extends StatelessWidget {
  const _IssueDetail({
    required this.label,
    required this.text,
    required this.color,
  });

  final String label;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label.toUpperCase(),
          style: const TextStyle(
            fontSize: 8.5,
            letterSpacing: 1.1,
            fontWeight: FontWeight.w800,
            color: AppColors.textMuted,
          ),
        ),
        const SizedBox(height: 4),
        SelectableText(
          text,
          style: TextStyle(fontSize: 10.5, height: 1.5, color: color),
        ),
      ],
    );
  }
}

class _RecommendationsCard extends StatelessWidget {
  const _RecommendationsCard({required this.recommendations});

  final List<String> recommendations;

  @override
  Widget build(BuildContext context) {
    return WifexCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          for (var index = 0; index < recommendations.length; index++)
            Padding(
              padding: EdgeInsets.only(
                bottom: index == recommendations.length - 1 ? 0 : 11,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 20,
                    height: 20,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppColors.cyan.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: AppColors.cyan.withValues(alpha: 0.25),
                      ),
                    ),
                    child: Text(
                      '${index + 1}',
                      style: const TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        color: AppColors.cyan,
                      ),
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      recommendations[index],
                      style: const TextStyle(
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
    );
  }
}
