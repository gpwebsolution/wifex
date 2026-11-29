import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

class TabHeader extends StatelessWidget {
  const TabHeader({
    super.key,
    required this.eyebrow,
    required this.title,
    required this.subtitle,
    this.actions = const [],
  });

  final String eyebrow;
  final String title;
  final String subtitle;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 6,
              height: 6,
              decoration: const BoxDecoration(
                color: AppColors.cyan,
                shape: BoxShape.circle,
                boxShadow: [BoxShadow(color: AppColors.cyan, blurRadius: 6)],
              ),
            ),
            const SizedBox(width: 7),
            Text(
              eyebrow.toUpperCase(),
              style: const TextStyle(
                fontSize: 8.5,
                letterSpacing: 2.2,
                fontWeight: FontWeight.w700,
                color: AppColors.cyan,
              ),
            ),
            const Spacer(),
            ...actions,
          ],
        ),
        const SizedBox(height: 10),
        Text(
          title,
          style: const TextStyle(
            fontSize: 25,
            fontWeight: FontWeight.w700,
            letterSpacing: -0.7,
            color: AppColors.textPrimary,
            height: 1.1,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          subtitle,
          style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
        ),
      ],
    );
  }
}
