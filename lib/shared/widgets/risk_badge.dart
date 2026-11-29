import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../models/security_models.dart';

class RiskBadge extends StatelessWidget {
  const RiskBadge({super.key, required this.severity, this.compact = false});

  final SecuritySeverity severity;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final color = AppColors.riskColor(severity.key);
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 7 : 9,
        vertical: compact ? 3 : 4,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.4)),
      ),
      child: Text(
        severity.label.toUpperCase(),
        style: TextStyle(
          fontSize: compact ? 8.5 : 9.5,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.8,
          color: color,
        ),
      ),
    );
  }
}
