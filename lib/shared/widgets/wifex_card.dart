import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

class WifexCard extends StatelessWidget {
  const WifexCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.gradient,
    this.borderColor,
    this.radius = 20,
    this.glow = false,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Gradient? gradient;
  final Color? borderColor;
  final double radius;
  final bool glow;

  @override
  Widget build(BuildContext context) {
    final content = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: gradient == null ? AppColors.surface : null,
        gradient: gradient,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: borderColor ?? AppColors.border, width: 1),
        boxShadow: [
          if (glow)
            BoxShadow(
              color: AppColors.primary.withValues(alpha: 0.12),
              blurRadius: 36,
              spreadRadius: -12,
            ),
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.25),
            blurRadius: 18,
            offset: const Offset(0, 8),
            spreadRadius: -12,
          ),
        ],
      ),
      child: child,
    );

    if (onTap == null) return content;

    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          splashColor: AppColors.cyan.withValues(alpha: 0.08),
          highlightColor: AppColors.cyan.withValues(alpha: 0.04),
          child: content,
        ),
      ),
    );
  }
}
