import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../models/security_models.dart';

class SecurityScoreGauge extends StatelessWidget {
  const SecurityScoreGauge({
    super.key,
    required this.score,
    required this.grade,
    this.size = 164,
  });

  final int score;
  final SecurityGrade grade;
  final double size;

  Color get _color {
    if (score >= 90) return AppColors.success;
    if (score >= 70) return AppColors.cyan;
    if (score >= 50) return AppColors.warning;
    return AppColors.danger;
  }

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: score / 100),
      duration: const Duration(milliseconds: 1100),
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
                painter: _ScorePainter(progress: value, color: _color),
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${(value * 100).round()}',
                    style: TextStyle(
                      fontSize: size * 0.26,
                      fontWeight: FontWeight.w800,
                      height: 1,
                      letterSpacing: -1.5,
                      color: _color,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '/ 100',
                    style: TextStyle(
                      fontSize: size * 0.075,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 1,
                      color: AppColors.textMuted,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: _color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: _color.withValues(alpha: 0.35)),
                    ),
                    child: Text(
                      grade.label.toUpperCase(),
                      style: TextStyle(
                        fontSize: size * 0.06,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1,
                        color: _color,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ScorePainter extends CustomPainter {
  const _ScorePainter({required this.progress, required this.color});

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 8;
    final rect = Rect.fromCircle(center: center, radius: radius);
    const start = -math.pi / 2;
    const full = math.pi * 2;

    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10
      ..color = AppColors.border.withValues(alpha: 0.7);
    canvas.drawArc(rect, start, full, false, track);

    if (progress <= 0) return;

    final gradient = SweepGradient(
      colors: [color.withValues(alpha: 0.55), color],
      transform: const GradientRotation(-math.pi / 2),
    ).createShader(rect);

    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round
      ..shader = gradient;
    canvas.drawArc(
      rect,
      start,
      full * progress.clamp(0.0, 1.0).toDouble(),
      false,
      paint,
    );

    final dotAngle = start + full * progress.clamp(0.0, 1.0).toDouble();
    final dot = Offset(
      center.dx + radius * math.cos(dotAngle),
      center.dy + radius * math.sin(dotAngle),
    );
    canvas.drawCircle(dot, 4.5, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _ScorePainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}
