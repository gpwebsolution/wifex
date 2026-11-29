import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/models/wifi_network.dart';
import '../../../shared/widgets/app_chip.dart';
import '../../../shared/widgets/metric_row.dart';
import '../../../shared/widgets/signal_gauge.dart';
import '../../../shared/widgets/wifex_card.dart';
import '../wifi_scanner_controller.dart';
import 'network_tile.dart';

Future<void> showNetworkDetails(BuildContext context, WifiNetwork network) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => NetworkDetailsSheet(network: network),
  );
}

class NetworkDetailsSheet extends ConsumerWidget {
  const NetworkDetailsSheet({super.key, required this.network});

  final WifiNetwork network;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(wifiScannerProvider);
    final selected = state.compareBssids.contains(network.bssid);
    final color = securityColor(network.security);
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.86,
      ),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 38,
            height: 4,
            margin: const EdgeInsets.only(top: 10),
            decoration: BoxDecoration(
              color: AppColors.border,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 14, 18, 30),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              network.displaySsid,
                              style: const TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              network.vendor,
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close_rounded, size: 20),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Center(child: SignalGauge(rssi: network.rssi, size: 158)),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      StatusPill(
                        label: network.security.label,
                        color: color,
                        showDot: false,
                      ),
                      const SizedBox(width: 6),
                      StatusPill(
                        label: network.band,
                        color: AppColors.info,
                        showDot: false,
                      ),
                      if (network.isConnected) ...[
                        const SizedBox(width: 6),
                        const StatusPill(
                          label: 'Conectada',
                          color: AppColors.success,
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 18),
                  WifexCard(
                    padding: const EdgeInsets.fromLTRB(14, 4, 14, 4),
                    child: Column(
                      children: [
                        MetricRow(
                          label: 'BSSID',
                          value: network.bssid.isEmpty
                              ? 'Não disponível'
                              : network.bssid,
                          icon: Icons.router_outlined,
                          trailing: network.bssid.isEmpty
                              ? null
                              : IconButton(
                                  visualDensity: VisualDensity.compact,
                                  iconSize: 15,
                                  onPressed: () {
                                    Clipboard.setData(
                                      ClipboardData(text: network.bssid),
                                    );
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text('BSSID copiado'),
                                      ),
                                    );
                                  },
                                  icon: const Icon(Icons.copy_rounded),
                                ),
                        ),
                        MetricRow(
                          label: 'Frequência',
                          value: '${network.frequencyMhz} MHz',
                          icon: Icons.settings_input_antenna_rounded,
                        ),
                        MetricRow(
                          label: 'Canal',
                          value: '${network.channel ?? '—'} (${network.band})',
                          icon: Icons.grid_view_rounded,
                        ),
                        MetricRow(
                          label: 'Largura do canal',
                          value: Formatters.rssiWidth(network.channelWidthMhz),
                          icon: Icons.swap_horiz_rounded,
                        ),
                        MetricRow(
                          label: 'Padrão Wi-Fi',
                          value: network.wifiStandard,
                          icon: Icons.wifi_rounded,
                        ),
                        MetricRow(
                          label: 'Segurança',
                          value: network.security.label,
                          icon: Icons.shield_outlined,
                          valueColor: color,
                        ),
                        MetricRow(
                          label: 'Fabricante provável',
                          value: network.vendor,
                          icon: Icons.factory_outlined,
                        ),
                        MetricRow(
                          label: 'Última identificação',
                          value: network.lastSeen == null
                              ? '—'
                              : Formatters.dateTime(network.lastSeen!),
                          icon: Icons.schedule_rounded,
                          showDivider: false,
                        ),
                      ],
                    ),
                  ),
                  if (network.security.isOpen || network.security.isLegacy) ...[
                    const SizedBox(height: 12),
                    InfoNote(
                      title: 'Configuração insegura',
                      color: AppColors.warning,
                      icon: Icons.warning_amber_rounded,
                      text: network.security.isOpen
                          ? 'Esta rede não exige autenticação. O tráfego pode '
                                'ser observado por terceiros. Evite transmitir '
                                'dados sensíveis.'
                          : 'Esta rede usa um protocolo obsoleto '
                                '(${network.security.label}). WEP e WPA original '
                                'possuem fraquezas conhecidas. Recomenda-se '
                                'WPA2-AES ou WPA3.',
                    ),
                  ],
                  const SizedBox(height: 12),
                  WifexCard(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'CAPABILITIES (ANDROID)',
                          style: TextStyle(
                            fontSize: 8.5,
                            letterSpacing: 1.2,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textMuted,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          network.capabilities.isEmpty
                              ? 'Não disponível'
                              : network.capabilities,
                          style: const TextStyle(
                            fontSize: 10,
                            height: 1.5,
                            color: AppColors.textSecondary,
                            fontFamily: 'monospace',
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            ref
                                .read(wifiScannerProvider.notifier)
                                .toggleCompare(network.bssid);
                            Navigator.of(context).pop();
                          },
                          icon: Icon(
                            selected
                                ? Icons.remove_circle_outline
                                : Icons.compare_arrows_rounded,
                            size: 17,
                          ),
                          label: Text(
                            selected ? 'Remover da comparação' : 'Comparar',
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'O Android pode limitar ou ocultar BSSID, largura de canal '
                    'e padrão Wi-Fi dependendo da versão e das permissões.',
                    style: TextStyle(
                      fontSize: 9.5,
                      height: 1.4,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
