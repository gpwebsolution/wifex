import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../wifi_scanner_controller.dart';
import 'network_tile.dart';

Future<void> showNetworkComparison(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (context) => const _CompareSheet(),
  );
}

class _CompareSheet extends ConsumerWidget {
  const _CompareSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final networks = ref.watch(wifiScannerProvider).compareSelection;
    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.8,
      ),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 26),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.compare_arrows_rounded,
                color: AppColors.cyan,
                size: 20,
              ),
              const SizedBox(width: 8),
              const Text(
                'Comparação de redes',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const Spacer(),
              IconButton(
                onPressed: () => Navigator.of(context).pop(),
                icon: const Icon(Icons.close_rounded, size: 20),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (networks.length < 2)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Text(
                'Selecione ao menos duas redes (toque e segure na lista).',
                style: TextStyle(color: AppColors.textMuted, fontSize: 12),
              ),
            )
          else
            Flexible(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: SingleChildScrollView(
                  child: DataTable(
                    headingRowHeight: 36,
                    dataRowMinHeight: 34,
                    dataRowMaxHeight: 44,
                    columnSpacing: 20,
                    headingTextStyle: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textMuted,
                      letterSpacing: 0.5,
                    ),
                    dataTextStyle: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textPrimary,
                    ),
                    border: TableBorder(
                      horizontalInside: BorderSide(
                        color: AppColors.borderSoft.withValues(alpha: 0.6),
                      ),
                    ),
                    columns: const [
                      DataColumn(label: Text('REDE')),
                      DataColumn(label: Text('RSSI')),
                      DataColumn(label: Text('CANAL')),
                      DataColumn(label: Text('BANDA')),
                      DataColumn(label: Text('SEGURANÇA')),
                      DataColumn(label: Text('LARGURA')),
                      DataColumn(label: Text('FABRICANTE')),
                    ],
                    rows: networks
                        .map(
                          (network) => DataRow(
                            cells: [
                              DataCell(
                                ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: 150,
                                  ),
                                  child: Text(
                                    network.displaySsid,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                              DataCell(
                                Text(
                                  Formatters.dbm(network.rssi),
                                  style: TextStyle(
                                    color: AppColors.signalColor(network.rssi),
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              DataCell(Text('${network.channel ?? '—'}')),
                              DataCell(Text(network.bandShort)),
                              DataCell(
                                Text(
                                  network.security.label,
                                  style: TextStyle(
                                    color: securityColor(network.security),
                                  ),
                                ),
                              ),
                              DataCell(Text('${network.channelWidthMhz} MHz')),
                              DataCell(
                                ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxWidth: 130,
                                  ),
                                  child: Text(
                                    network.vendor,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        )
                        .toList(growable: false),
                  ),
                ),
              ),
            ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: () {
                ref.read(wifiScannerProvider.notifier).clearCompare();
                Navigator.of(context).pop();
              },
              icon: const Icon(Icons.clear_all_rounded, size: 17),
              label: const Text('Limpar seleção'),
            ),
          ),
        ],
      ),
    );
  }
}
