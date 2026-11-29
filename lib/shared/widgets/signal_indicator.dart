import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

class SignalBars extends StatelessWidget {
  const SignalBars({super.key, required this.rssi, this.size = 1.0});

  final int? rssi;
  final double size;

  @override
  Widget build(BuildContext context) {
    final percent = rssi == null ? 0 : ((rssi! + 100) / 70 * 100).clamp(0, 100);
    final active = percent >= 75
        ? 4
        : percent >= 50
        ? 3
        : percent >= 25
        ? 2
        : percent > 0
        ? 1
        : 0;
    final color = AppColors.signalColor(rssi);
    final heights = [5.0, 9.0, 13.0, 17.0];
    return SizedBox(
      height: 18 * size,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisSize: MainAxisSize.min,
        children: List.generate(4, (index) {
          final enabled = index < active;
          return Container(
            width: 3.5 * size,
            height: heights[index] * size,
            margin: EdgeInsets.only(right: index == 3 ? 0 : 2.5 * size),
            decoration: BoxDecoration(
              color: enabled ? color : AppColors.border,
              borderRadius: BorderRadius.circular(1.5),
            ),
          );
        }),
      ),
    );
  }
}

class SignalDot extends StatelessWidget {
  const SignalDot({super.key, required this.rssi, this.size = 8});

  final int? rssi;
  final double size;

  @override
  Widget build(BuildContext context) {
    final color = AppColors.signalColor(rssi);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.6),
            blurRadius: 6,
            spreadRadius: 1,
          ),
        ],
      ),
    );
  }
}
