import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../shared/models/history_entry.dart';
import '../../shared/models/network_models.dart';
import '../../shared/models/wifi_network.dart';
import '../../shared/providers/core_providers.dart';
import '../../shared/widgets/app_chip.dart';
import '../../shared/widgets/metric_row.dart';
import '../../shared/widgets/section_header.dart';
import '../../shared/widgets/security_score_gauge.dart';
import '../../shared/widgets/signal_indicator.dart';
import '../../shared/widgets/stat_tile.dart';
import '../../shared/widgets/wifex_backdrop.dart';
import '../../shared/widgets/wifex_card.dart';
import '../../shared/widgets/wifex_logo.dart';
import '../device_scanner/device_scanner_controller.dart';
import '../security/security_controller.dart';
import '../wifi_scanner/wifi_scanner_controller.dart';

final recentHistoryProvider = FutureProvider<List<HistoryEntry>>((ref) async {
  return ref.watch(databaseProvider).getHistory(limit: 5);
});

class DashboardPage extends ConsumerStatefulWidget {
  const DashboardPage({super.key});

  @override
  ConsumerState<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends ConsumerState<DashboardPage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(deviceScannerProvider.notifier).loadSaved();
    });
  }

  Future<void> _refresh() async {
    ref.invalidate(connectionStreamProvider);
    ref.invalidate(recentHistoryProvider);
    await ref.read(deviceScannerProvider.notifier).loadSaved();
    final scanner = ref.read(wifiScannerProvider);
    if (scanner.networks.isNotEmpty) {
      await ref.read(wifiScannerProvider.notifier).refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    final connection = ref.watch(connectionStreamProvider);
    final scanner = ref.watch(wifiScannerProvider);
    final devices = ref.watch(deviceScannerProvider);
    final security = ref.watch(securityControllerProvider);
    final history = ref.watch(recentHistoryProvider);
    final openCount = scanner.networks
        .where(
          (network) =>
              network.security.isOpen || network.security == WifiSecurity.owe,
        )
        .length;
    final strongest = scanner.networks.isEmpty ? null : scanner.networks.first;

    return WifexBackdrop(
      child: SafeArea(
        child: RefreshIndicator(
          color: AppColors.cyan,
          backgroundColor: AppColors.surfaceHigh,
          onRefresh: _refresh,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
            children: [
              Row(
                children: [
                  const WifexLogo(),
                  const Spacer(),
                  IconButton(
                    tooltip: 'Atualizar',
                    onPressed: _refresh,
                    icon: const Icon(Icons.refresh_rounded, size: 21),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              const Text(
                'Command Center',
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.8,
                  color: AppColors.textPrimary,
                  height: 1.1,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Visão operacional da sua rede, em tempo real.',
                style: TextStyle(fontSize: 12, color: AppColors.textMuted),
              ),
              const SizedBox(height: 16),
              _ConnectionHero(
                connection: connection,
                onRetry: () => ref.invalidate(connectionStreamProvider),
              ),
              const SizedBox(height: 18),
              const SectionHeader(
                title: 'Ações rápidas',
                subtitle: 'Fluxos principais do WIFEX',
              ),
              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 2,
                mainAxisSpacing: 9,
                crossAxisSpacing: 9,
                childAspectRatio: 2.45,
                children: [
                  _QuickAction(
                    title: 'Escanear Wi-Fi',
                    subtitle: '${scanner.networks.length} redes',
                    icon: Icons.wifi_find_rounded,
                    color: AppColors.cyan,
                    onTap: () => context.go('/scanner'),
                  ),
                  _QuickAction(
                    title: 'Dispositivos',
                    subtitle: '${devices.devices.length} no inventário',
                    icon: Icons.devices_rounded,
                    color: AppColors.info,
                    onTap: () => context.go('/devices'),
                  ),
                  _QuickAction(
                    title: 'Auditar rede',
                    subtitle: security.hasAudit
                        ? 'Score ${security.audit!.score}/100'
                        : 'Segurança e riscos',
                    icon: Icons.shield_rounded,
                    color: AppColors.warning,
                    onTap: () => context.go('/security'),
                  ),
                  _QuickAction(
                    title: 'Ferramentas',
                    subtitle: 'Ping, DNS, portas',
                    icon: Icons.build_rounded,
                    color: AppColors.success,
                    onTap: () => context.go('/tools'),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              const SectionHeader(
                title: 'Visão da rede',
                subtitle: 'Indicadores da última coleta',
              ),
              Row(
                children: [
                  Expanded(
                    child: StatTile(
                      label: 'Redes visíveis',
                      value: '${scanner.networks.length}',
                      icon: Icons.wifi_rounded,
                      footnote: strongest == null
                          ? 'Execute o scanner'
                          : 'Mais forte: ${strongest.displaySsid}',
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: StatTile(
                      label: 'Redes abertas',
                      value: '$openCount',
                      icon: Icons.lock_open_rounded,
                      accent: openCount > 0
                          ? AppColors.warning
                          : AppColors.success,
                      footnote: openCount > 0
                          ? 'Evite dados sensíveis'
                          : 'Nenhuma detectada',
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 9),
              Row(
                children: [
                  Expanded(
                    child: StatTile(
                      label: 'Dispositivos online',
                      value: '${devices.onlineCount}',
                      icon: Icons.lan_rounded,
                      footnote: devices.unknownCount > 0
                          ? '${devices.unknownCount} desconhecido(s)'
                          : '${devices.devices.length} no histórico',
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: StatTile(
                      label: 'Security score',
                      value: security.audit == null
                          ? '—'
                          : '${security.audit!.score}',
                      unit: security.audit == null ? null : '/100',
                      icon: Icons.verified_user_rounded,
                      accent: security.audit == null
                          ? AppColors.textMuted
                          : AppColors.riskColor(security.audit!.grade.key),
                      footnote: security.audit == null
                          ? 'Auditoria não executada'
                          : security.audit!.grade.label,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              SectionHeader(
                title: 'Redes próximas',
                subtitle: 'Ordenadas por intensidade de sinal',
                trailing: TextButton(
                  onPressed: () => context.go('/scanner'),
                  child: const Text('Ver todas'),
                ),
              ),
              if (scanner.networks.isEmpty)
                InfoNote(
                  title: 'Nenhuma varredura recente',
                  text:
                      scanner.error ??
                      'Abra o Wi-Fi Scanner para identificar redes, canais e '
                          'a segurança anunciada por cada ponto de acesso.',
                  icon: Icons.wifi_find_rounded,
                  color: AppColors.info,
                )
              else
                WifexCard(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Column(
                    children: [
                      for (final network in scanner.networks.take(3))
                        _NearbyRow(
                          network: network,
                          onTap: () => context.go('/scanner'),
                        ),
                    ],
                  ),
                ),
              const SizedBox(height: 18),
              SectionHeader(
                title: 'Segurança',
                subtitle: 'Última auditoria defensiva',
                trailing: TextButton(
                  onPressed: () => context.go('/security'),
                  child: Text(security.hasAudit ? 'Detalhes' : 'Auditar'),
                ),
              ),
              if (security.audit == null)
                WifexCard(
                  child: Row(
                    children: [
                      Container(
                        width: 52,
                        height: 52,
                        decoration: BoxDecoration(
                          color: AppColors.warning.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: AppColors.warning.withValues(alpha: 0.3),
                          ),
                        ),
                        child: const Icon(
                          Icons.shield_outlined,
                          color: AppColors.warning,
                          size: 24,
                        ),
                      ),
                      const SizedBox(width: 13),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Rede ainda não auditada',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            SizedBox(height: 3),
                            Text(
                              'Verifique protocolo Wi-Fi, WPS, DNS, '
                              'dispositivos desconhecidos e portas do gateway.',
                              style: TextStyle(
                                fontSize: 10.5,
                                height: 1.45,
                                color: AppColors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                )
              else
                WifexCard(
                  gradient: AppColors.heroGradient,
                  borderColor: AppColors.primary.withValues(alpha: 0.25),
                  child: Row(
                    children: [
                      SecurityScoreGauge(
                        score: security.audit!.score,
                        grade: security.audit!.grade,
                        size: 104,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              security.audit!.networkSsid,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              security.audit!.summary,
                              maxLines: 3,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 10,
                                height: 1.4,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 8),
                            StatusPill(
                              label: security.audit!.gatewayScanPerformed
                                  ? 'Gateway verificado'
                                  : 'Análise passiva',
                              color: security.audit!.gatewayScanPerformed
                                  ? AppColors.success
                                  : AppColors.textMuted,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 18),
              SectionHeader(
                title: 'Atividade recente',
                subtitle: 'Resultados salvos no dispositivo',
                trailing: TextButton(
                  onPressed: () => context.push('/history'),
                  child: const Text('Histórico'),
                ),
              ),
              history.when(
                loading: () => const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Center(
                    child: SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                ),
                error: (error, _) => InfoNote(
                  text: 'Não foi possível ler o histórico: $error',
                  icon: Icons.storage_rounded,
                  color: AppColors.danger,
                ),
                data: (entries) {
                  if (entries.isEmpty) {
                    return const InfoNote(
                      text:
                          'Nenhuma atividade salva. Varreduras, auditorias e '
                          'testes aparecerão aqui automaticamente.',
                      icon: Icons.history_rounded,
                    );
                  }
                  return WifexCard(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(
                      children: [
                        for (final entry in entries) ...[
                          _HistoryRow(entry: entry),
                          if (entry != entries.last)
                            const Divider(height: 1, indent: 50),
                        ],
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(height: 18),
              const InfoNote(
                title: 'Uso responsável',
                text:
                    'Ferramentas ativas devem ser usadas apenas em redes e '
                    'dispositivos sob sua responsabilidade ou com autorização. '
                    'O WIFEX não contorna autenticação nem captura tráfego.',
                icon: Icons.gavel_outlined,
                color: AppColors.warning,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ConnectionHero extends StatelessWidget {
  const _ConnectionHero({required this.connection, required this.onRetry});

  final AsyncValue<ConnectionSnapshot> connection;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return WifexCard(
      gradient: AppColors.heroGradient,
      borderColor: AppColors.primary.withValues(alpha: 0.3),
      glow: true,
      child: connection.when(
        loading: () => const SizedBox(
          height: 110,
          child: Center(
            child: SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ),
        ),
        error: (error, _) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const StatusPill(
              label: 'Sem leitura nativa',
              color: AppColors.warning,
            ),
            const SizedBox(height: 12),
            const Text(
              'Conexão indisponível',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              error.toString().replaceFirst('Exception: ', ''),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 10,
                height: 1.4,
                color: AppColors.textMuted,
              ),
            ),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded, size: 16),
              label: const Text('Tentar novamente'),
            ),
          ],
        ),
        data: (snapshot) {
          final connected = snapshot.isConnected;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  StatusPill(
                    label: connected ? 'Conectado' : 'Desconectado',
                    color: connected ? AppColors.success : AppColors.danger,
                  ),
                  const Spacer(),
                  Text(
                    snapshot.isWifi
                        ? '${snapshot.band} · canal ${snapshot.channel ?? '—'}'
                        : snapshot.isVpn
                        ? 'VPN ativa'
                        : 'Rede não Wi-Fi',
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Text(
                snapshot.displaySsid,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.4,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                snapshot.ipAddress == null
                    ? 'IP local indisponível'
                    : '${snapshot.ipAddress}'
                          '${snapshot.prefixLength == null ? '' : '/${snapshot.prefixLength}'}'
                          ' · GW ${snapshot.gateway ?? '—'}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 10.5,
                  color: AppColors.textMuted,
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  SignalBars(rssi: snapshot.rssi, size: 1.3),
                  const SizedBox(width: 8),
                  Text(
                    snapshot.rssi == null ? '— dBm' : '${snapshot.rssi} dBm',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(width: 14),
                  const Icon(
                    Icons.speed_rounded,
                    size: 14,
                    color: AppColors.textMuted,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    Formatters.linkSpeed(snapshot.linkSpeedMbps),
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    snapshot.publicIp ?? '',
                    style: const TextStyle(
                      fontSize: 9.5,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return WifexCard(
      onTap: onTap,
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: color.withValues(alpha: 0.25)),
            ),
            child: Icon(icon, size: 17, color: color),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 9,
                    color: AppColors.textMuted,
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

class _NearbyRow extends StatelessWidget {
  const _NearbyRow({required this.network, required this.onTap});

  final WifiNetwork network;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            SignalBars(rssi: network.rssi),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          network.displaySsid,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      if (network.isConnected) ...[
                        const SizedBox(width: 6),
                        const StatusPill(
                          label: 'Atual',
                          color: AppColors.success,
                          showDot: false,
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${network.security.label} · ${network.bandShort} · '
                    'canal ${network.channel ?? '—'}',
                    style: const TextStyle(
                      fontSize: 9.5,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '${network.rssi}',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: AppColors.signalColor(network.rssi),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({required this.entry});

  final HistoryEntry entry;

  @override
  Widget build(BuildContext context) {
    final icon = switch (entry.kind) {
      HistoryKind.scan => Icons.wifi_find_rounded,
      HistoryKind.audit => Icons.shield_rounded,
      HistoryKind.speedTest => Icons.speed_rounded,
      HistoryKind.devices => Icons.devices_rounded,
      HistoryKind.diagnostic => Icons.network_ping_rounded,
      HistoryKind.monitor => Icons.monitor_heart_rounded,
      HistoryKind.report => Icons.picture_as_pdf_rounded,
      HistoryKind.signalMap => Icons.map_rounded,
    };
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(9),
              border: Border.all(color: AppColors.borderSoft),
            ),
            child: Icon(icon, size: 15, color: AppColors.cyan),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  entry.subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 9.5,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            Formatters.dateTime(entry.createdAt),
            style: const TextStyle(fontSize: 8.5, color: AppColors.textMuted),
          ),
        ],
      ),
    );
  }
}
