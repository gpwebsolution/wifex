import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';

class SignalGauge extends StatelessWidget {
  const SignalGauge({
    super.key,
    required this.rssi,
    this.size = 148,
    this.showLabel = true,
  });

  final int? rssi;
  final double size;
  final bool showLabel;

  @override
  Widget build(BuildContext context) {
    final target = rssi == null ? 0.0 : ((rssi! + 100) / 70).clamp(0.0, 1.0);
    final color = AppColors.signalColor(rssi);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: target),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      builder: (context, value, _) {
        return SizedBox(
          width: size,
          height: size,
          child: Stack(
            alignment: Alignment.center,
            children: [
              CustomPaint(
                size: Size.square(size),
                painter: _GaugePainter(progress: value, color: color),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    rssi == null ? '—' : '$rssi',
                    style: TextStyle(
                      fontSize: size * 0.22,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -1,
                      color: AppColors.textPrimary,
                      height: 1,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'dBm',
                    style: TextStyle(
                      fontSize: size * 0.075,
                      color: AppColors.textMuted,
                      letterSpacing: 1.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (showLabel) ...[
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: color.withValues(alpha: 0.3)),
                      ),
                      child: Text(
                        Formatters.signalLabel(rssi),
                        style: TextStyle(
                          fontSize: size * 0.065,
                          fontWeight: FontWeight.w700,
                          color: color,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _GaugePainter extends CustomPainter {
  const _GaugePainter({required this.progress, required this.color});

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 10;
    final rect = Rect.fromCircle(center: center, radius: radius);
    const start = math.pi * 0.75;
    const sweep = math.pi * 1.5;

    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round
      ..color = AppColors.border.withValues(alpha: 0.8);
    canvas.drawArc(rect, start, sweep, false, track);

    if (progress <= 0) return;

    final gradient = SweepGradient(
      colors: const [
        AppColors.danger,
        AppColors.warning,
        AppColors.cyan,
        AppColors.success,
      ],
      stops: const [0.0, 0.4, 0.7, 1.0],
      transform: const GradientRotation(start),
    ).createShader(rect);

    final valuePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 9
      ..strokeCap = StrokeCap.round
      ..shader = gradient;
    canvas.drawArc(rect, start, sweep * progress, false, valuePaint);

    final dotAngle = start + sweep * progress;
    final dotCenter = Offset(
      center.dx + radius * math.cos(dotAngle),
      center.dy + radius * math.sin(dotAngle),
    );
    canvas.drawCircle(dotCenter, 4.5, Paint()..color = color);
    canvas.drawCircle(
      dotCenter,
      8,
      Paint()
        ..color = color.withValues(alpha: 0.25)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(covariant _GaugePainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}
