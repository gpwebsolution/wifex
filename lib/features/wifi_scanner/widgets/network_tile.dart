import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../shared/models/wifi_network.dart';
import '../../../shared/widgets/signal_indicator.dart';
import '../../../shared/widgets/wifex_card.dart';

Color securityColor(WifiSecurity security) {
  switch (security) {
    case WifiSecurity.open:
      return AppColors.danger;
    case WifiSecurity.wep:
    case WifiSecurity.wpa:
      return AppColors.warning;
    case WifiSecurity.wpa2:
      return AppColors.cyan;
    case WifiSecurity.wpa2Wpa3:
    case WifiSecurity.wpa3:
      return AppColors.success;
    case WifiSecurity.enterprise:
      return AppColors.info;
    case WifiSecurity.owe:
      return AppColors.info;
    case WifiSecurity.unknown:
      return AppColors.textMuted;
  }
}

class NetworkTile extends StatelessWidget {
  const NetworkTile({
    super.key,
    required this.network,
    required this.onTap,
    this.onLongPress,
    this.compareSelected = false,
  });

  final WifiNetwork network;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;
  final bool compareSelected;

  @override
  Widget build(BuildContext context) {
    final color = securityColor(network.security);
    return WifexCard(
      onTap: onTap,
      borderColor: network.isConnected
          ? AppColors.cyan.withValues(alpha: 0.45)
          : compareSelected
          ? AppColors.primary.withValues(alpha: 0.5)
          : AppColors.borderSoft,
      padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
      child: GestureDetector(
        onLongPress: onLongPress,
        behavior: HitTestBehavior.opaque,
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: AppColors.signalColor(network.rssi)
                    .withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppColors.signalColor(network.rssi)
                      .withValues(alpha: 0.25),
                ),
              ),
              child: Icon(
                network.band == '5 GHz'
                    ? Icons.wifi_rounded
                    : network.band == '6 GHz'
                    ? Icons.wifi_tethering_rounded
                    : Icons.wifi_2_bar_rounded,
                size: 19,
                color: AppColors.signalColor(network.rssi),
              ),
            ),
            const SizedBox(width: 11),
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
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      if (network.isConnected) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 5,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.cyan.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(5),
                          ),
                          child: const Text(
                            'ATUAL',
                            style: TextStyle(
                              fontSize: 7,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.5,
                              color: AppColors.cyan,
                            ),
                          ),
                        ),
                      ],
                      if (compareSelected) ...[
                        const SizedBox(width: 5),
                        const Icon(
                          Icons.compare_arrows_rounded,
                          size: 13,
                          color: AppColors.primary,
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${network.bssid.isEmpty ? 'BSSID indisponível' : network.bssid}'
                    ' · ${network.vendor}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 9.5,
                      color: AppColors.textMuted,
                    ),
                  ),
                  const SizedBox(height: 7),
                  Wrap(
                    spacing: 5,
                    runSpacing: 4,
                    children: [
                      _MiniTag(
                        label: network.bandShort,
                        color: AppColors.textSecondary,
                      ),
                      _MiniTag(
                        label: 'CH ${network.channel ?? '—'}',
                        color: AppColors.textSecondary,
                      ),
                      _MiniTag(
                        label: network.security.shortLabel,
                        color: color,
                      ),
                      if (network.channelWidthMhz > 20)
                        _MiniTag(
                          label: '${network.channelWidthMhz} MHz',
                          color: AppColors.textSecondary,
                        ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                SignalBars(rssi: network.rssi, size: 1.1),
                const SizedBox(height: 4),
                Text(
                  Formatters.dbm(network.rssi),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.signalColor(network.rssi),
                  ),
                ),
                Text(
                  network.signalQuality,
                  style: const TextStyle(
                    fontSize: 8.5,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _MiniTag extends StatelessWidget {
  const _MiniTag({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: color.withValues(alpha: 0.18)),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 8.5,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.3,
          color: color,
        ),
      ),
    );
  }
}
