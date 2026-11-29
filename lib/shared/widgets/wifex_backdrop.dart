import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

class WifexBackdrop extends StatelessWidget {
  const WifexBackdrop({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(gradient: AppColors.backgroundGradient),
      child: CustomPaint(painter: const _BackdropPainter(), child: child),
    );
  }
}

class _BackdropPainter extends CustomPainter {
  const _BackdropPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final glow = Paint()
      ..shader =
          RadialGradient(
            colors: [
              AppColors.primary.withValues(alpha: 0.10),
              Colors.transparent,
            ],
          ).createShader(
            Rect.fromCircle(
              center: Offset(size.width * 0.85, -20),
              radius: size.width * 0.8,
            ),
          );
    canvas.drawRect(Offset.zero & size, glow);

    final grid = Paint()
      ..color = AppColors.borderSoft.withValues(alpha: 0.35)
      ..strokeWidth = 0.6;
    const step = 48.0;
    for (var x = 0.0; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), grid);
    }
    for (var y = 0.0; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
