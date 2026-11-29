import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../shared/providers/core_providers.dart';
import '../../shared/widgets/app_chip.dart';
import '../../shared/widgets/empty_state.dart';
import '../../shared/widgets/metric_row.dart';
import '../../shared/widgets/tab_header.dart';
import '../../shared/widgets/wifex_backdrop.dart';
import '../../shared/widgets/wifex_card.dart';
import 'wifi_scanner_controller.dart';
import 'widgets/compare_sheet.dart';
import 'widgets/network_details_sheet.dart';
import 'widgets/network_tile.dart';

class WifiScannerPage extends ConsumerStatefulWidget {
  const WifiScannerPage({super.key});

  @override
  ConsumerState<WifiScannerPage> createState() => _WifiScannerPageState();
}

class _WifiScannerPageState extends ConsumerState<WifiScannerPage> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final state = ref.read(wifiScannerProvider);
      if (state.lastScan == null && !state.loading) {
        ref.read(wifiScannerProvider.notifier).refresh();
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _handlePermissions() async {
    final result = await ref
        .read(permissionServiceProvider)
        .requestWifiPermissions();
    if (!mounted) return;
    if (!result.granted && result.permanentlyDenied) {
      await ref.read(permissionServiceProvider).openSettings();
      return;
    }
    if (result.granted) {
      await ref.read(wifiScannerProvider.notifier).refresh();
    } else {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(result.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(wifiScannerProvider);
    final networks = state.filtered;
    final compareCount = state.compareBssids.length;

    return WifexBackdrop(
      child: SafeArea(
        child: RefreshIndicator(
          color: AppColors.cyan,
          backgroundColor: AppColors.surfaceHigh,
          onRefresh: () => ref
              .read(wifiScannerProvider.notifier)
              .refresh(forceRefresh: true),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 36),
            children: [
              TabHeader(
                eyebrow: 'WIFEX · SCANNER',
                title: 'Wi-Fi Scanner',
                subtitle: '${state.networks.length} redes identificadas',
                actions: [
                  IconButton(
                    tooltip: 'Analisador de canais',
                    onPressed: () => context.push('/channels'),
                    icon: const Icon(Icons.bar_chart_rounded, size: 21),
                  ),
                  IconButton(
                    tooltip: 'Atualizar varredura',
                    onPressed: state.loading
                        ? null
                        : () => ref
                              .read(wifiScannerProvider.notifier)
                              .refresh(forceRefresh: true),
                    icon: state.loading
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.refresh_rounded, size: 22),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _SummaryCard(state: state),
              if (state.error != null) ...[
                const SizedBox(height: 12),
                _ErrorCard(
                  message: state.error!,
                  needsPermission: state.needsPermission,
                  onRetry: () => ref
                      .read(wifiScannerProvider.notifier)
                      .refresh(forceRefresh: true),
                  onPermissions: _handlePermissions,
                ),
              ],
              const SizedBox(height: 14),
              TextField(
                controller: _searchController,
                onChanged: (value) =>
                    ref.read(wifiScannerProvider.notifier).setQuery(value),
                decoration: InputDecoration(
                  hintText: 'Pesquisar SSID, BSSID ou fabricante',
                  prefixIcon: const Icon(Icons.search_rounded, size: 20),
                  suffixIcon: state.query.isEmpty
                      ? null
                      : IconButton(
                          icon: const Icon(Icons.close_rounded, size: 18),
                          onPressed: () {
                            _searchController.clear();
                            ref.read(wifiScannerProvider.notifier).setQuery('');
                          },
                        ),
                ),
              ),
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final band in WifiBandFilter.values) ...[
                      AppChip(
                        label: band.label,
                        selected: state.band == band,
                        onTap: () => ref
                            .read(wifiScannerProvider.notifier)
                            .setBand(band),
                      ),
                      const SizedBox(width: 6),
                    ],
                    PopupMenuButton<WifiSortMode>(
                      tooltip: 'Ordenar',
                      color: AppColors.surfaceHigh,
                      onSelected: (mode) =>
                          ref.read(wifiScannerProvider.notifier).setSort(mode),
                      itemBuilder: (context) => WifiSortMode.values
                          .map(
                            (mode) => PopupMenuItem(
                              value: mode,
                              child: Row(
                                children: [
                                  Icon(
                                    mode == state.sort
                                        ? Icons.check_rounded
                                        : Icons.sort_rounded,
                                    size: 15,
                                    color: mode == state.sort
                                        ? AppColors.cyan
                                        : AppColors.textMuted,
                                  ),
                                  const SizedBox(width: 8),
                                  Text('Ordenar por ${mode.label}'),
                                ],
                              ),
                            ),
                          )
                          .toList(growable: false),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceHigh,
                          borderRadius: BorderRadius.circular(30),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: const Icon(
                          Icons.sort_rounded,
                          size: 16,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final security in WifiSecurityFilter.values) ...[
                      AppChip(
                        label: security.label,
                        selected: state.security == security,
                        accent: AppColors.info,
                        onTap: () => ref
                            .read(wifiScannerProvider.notifier)
                            .setSecurity(security),
                      ),
                      const SizedBox(width: 6),
                    ],
                  ],
                ),
              ),
              if (compareCount > 0) ...[
                const SizedBox(height: 12),
                WifexCard(
                  borderColor: AppColors.primary.withValues(alpha: 0.4),
                  padding: const EdgeInsets.fromLTRB(13, 10, 8, 10),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.compare_arrows_rounded,
                        size: 17,
                        color: AppColors.cyan,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '$compareCount rede(s) selecionada(s) para comparação',
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                      if (compareCount >= 2)
                        TextButton(
                          onPressed: () => showNetworkComparison(context),
                          child: const Text('Comparar'),
                        ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        onPressed: () => ref
                            .read(wifiScannerProvider.notifier)
                            .clearCompare(),
                        icon: const Icon(Icons.close_rounded, size: 16),
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 12),
              if (state.loading && state.networks.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 50),
                  child: Center(
                    child: CircularProgressIndicator(strokeWidth: 2.2),
                  ),
                )
              else if (networks.isEmpty)
                EmptyState(
                  icon: Icons.wifi_find_rounded,
                  title: state.lastScan == null
                      ? 'Nenhuma varredura realizada'
                      : 'Nenhuma rede corresponde ao filtro',
                  message: state.lastScan == null
                      ? 'Toque em escanear para consultar as redes Wi-Fi '
                            'próximas. O Android pode retornar resultados em cache.'
                      : 'Ajuste a busca ou os filtros de banda e segurança.',
                  action: FilledButton.icon(
                    onPressed: () => ref
                        .read(wifiScannerProvider.notifier)
                        .refresh(forceRefresh: true),
                    icon: const Icon(Icons.wifi_find_rounded, size: 18),
                    label: const Text('Escanear redes'),
                  ),
                )
              else
                for (final network in networks)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 9),
                    child: NetworkTile(
                      network: network,
                      compareSelected: state.compareBssids.contains(
                        network.bssid,
                      ),
                      onTap: () => showNetworkDetails(context, network),
                      onLongPress: () {
                        if (network.bssid.isEmpty) return;
                        ref
                            .read(wifiScannerProvider.notifier)
                            .toggleCompare(network.bssid);
                      },
                    ),
                  ),
              const SizedBox(height: 12),
              const InfoNote(
                title: 'Limitações do Android',
                text: AppConstants.wifiLimitations,
                icon: Icons.android_rounded,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  const _SummaryCard({required this.state});

  final WifiScannerState state;

  @override
  Widget build(BuildContext context) {
    final count24 = state.networks.where((e) => e.frequencyMhz < 2500).length;
    final count5 = state.networks
        .where((e) => e.frequencyMhz >= 2500 && e.frequencyMhz < 5925)
        .length;
    final count6 = state.networks.where((e) => e.frequencyMhz >= 5925).length;
    return WifexCard(
      gradient: AppColors.heroGradient,
      borderColor: AppColors.primary.withValues(alpha: 0.25),
      child: Column(
        children: [
          Row(
            children: [
              _SummaryValue(
                value: '${state.networks.length}',
                label: 'REDES',
                color: AppColors.cyan,
              ),
              _divider(),
              _SummaryValue(
                value: '$count24',
                label: '2.4 GHz',
                color: AppColors.textPrimary,
              ),
              _divider(),
              _SummaryValue(
                value: '$count5',
                label: '5 GHz',
                color: AppColors.textPrimary,
              ),
              _divider(),
              _SummaryValue(
                value: '$count6',
                label: '6 GHz',
                color: AppColors.textPrimary,
              ),
            ],
          ),
          const SizedBox(height: 12),
          const Divider(height: 1),
          const SizedBox(height: 10),
          Row(
            children: [
              const Icon(
                Icons.schedule_rounded,
                size: 12,
                color: AppColors.textMuted,
              ),
              const SizedBox(width: 5),
              Text(
                state.lastScan == null
                    ? 'Aguardando primeira varredura'
                    : 'Última: ${Formatters.dateTime(state.lastScan!)}',
                style: const TextStyle(
                  fontSize: 9.5,
                  color: AppColors.textMuted,
                ),
              ),
              const Spacer(),
              if (state.fromCache)
                const StatusPill(
                  label: 'cache',
                  color: AppColors.warning,
                  showDot: false,
                )
              else if (state.lastScan != null)
                const StatusPill(
                  label: 'recente',
                  color: AppColors.success,
                  showDot: false,
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _divider() => Container(
    width: 1,
    height: 28,
    margin: const EdgeInsets.symmetric(horizontal: 8),
    color: AppColors.border,
  );
}

class _SummaryValue extends StatelessWidget {
  const _SummaryValue({
    required this.value,
    required this.label,
    required this.color,
  });

  final String value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              color: color,
              height: 1,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: const TextStyle(
              fontSize: 8,
              letterSpacing: 0.8,
              fontWeight: FontWeight.w600,
              color: AppColors.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({
    required this.message,
    required this.needsPermission,
    required this.onRetry,
    required this.onPermissions,
  });

  final String message;
  final bool needsPermission;
  final VoidCallback onRetry;
  final VoidCallback onPermissions;

  @override
  Widget build(BuildContext context) {
    return WifexCard(
      borderColor: AppColors.danger.withValues(alpha: 0.35),
      padding: const EdgeInsets.all(13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.error_outline_rounded,
                size: 16,
                color: AppColors.danger,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  message,
                  style: const TextStyle(
                    fontSize: 11,
                    height: 1.5,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            children: [
              TextButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh_rounded, size: 15),
                label: const Text('Tentar novamente'),
              ),
              if (needsPermission)
                TextButton.icon(
                  onPressed: onPermissions,
                  icon: const Icon(Icons.lock_open_rounded, size: 15),
                  label: const Text('Permissões'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
