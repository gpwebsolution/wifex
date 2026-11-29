import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';

const double _tau = math.pi * 2;

class WifexAnimatedLogo extends StatefulWidget {
  const WifexAnimatedLogo({
    super.key,
    this.size = 210,
    this.showWordmark = true,
    this.repeat = true,
  });

  final double size;
  final bool showWordmark;
  final bool repeat;

  @override
  State<WifexAnimatedLogo> createState() => _WifexAnimatedLogoState();
}

class _WifexAnimatedLogoState extends State<WifexAnimatedLogo>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3600),
    );
    if (widget.repeat) {
      _controller.repeat();
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final markSize = widget.size * 0.78;
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        final t = _controller.value;
        final markIn = Curves.easeOutCubic.transform(
          ((t - 0.02) / 0.26).clamp(0.0, 1.0),
        );
        final taglineIn = ((t - 0.34) / 0.26).clamp(0.0, 1.0);
        final lineIn = Curves.easeOutCubic.transform(
          ((t - 0.22) / 0.30).clamp(0.0, 1.0),
        );

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: widget.size,
              height: widget.size,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _HudPainter(t),
                      isComplex: true,
                      willChange: true,
                    ),
                  ),
                  Opacity(
                    opacity: markIn,
                    child: Transform.scale(
                      scale: 0.82 + 0.18 * markIn,
                      child: SizedBox(
                        width: markSize,
                        height: markSize,
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            Image.asset(
                              'assets/branding/wifex_logo.png',
                              key: const ValueKey('wifex-animated-mark'),
                              fit: BoxFit.contain,
                              filterQuality: FilterQuality.high,
                              gaplessPlayback: true,
                            ),
                            ClipOval(
                              child: CustomPaint(
                                painter: _ScanlinePainter(t),
                                willChange: true,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (widget.showWordmark) ...[
              SizedBox(height: widget.size * 0.02),
              SizedBox(
                width: widget.size * 0.52,
                height: 1,
                child: Align(
                  alignment: Alignment.center,
                  child: FractionallySizedBox(
                    widthFactor: lineIn,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            Colors.transparent,
                            AppColors.cyan.withValues(alpha: 0.55),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              SizedBox(height: widget.size * 0.035),
              Opacity(
                opacity: taglineIn,
                child: Transform.translate(
                  offset: Offset(0, (1 - taglineIn) * 5),
                  child: Text(
                    AppConstants.tagline,
                    style: TextStyle(
                      fontSize: widget.size * 0.032,
                      fontWeight: FontWeight.w600,
                      letterSpacing: widget.size * 0.019,
                      color: AppColors.cyan.withValues(alpha: 0.72),
                      height: 1,
                    ),
                  ),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _ScanlinePainter extends CustomPainter {
  _ScanlinePainter(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    canvas.saveLayer(Offset.zero & size, Paint()..blendMode = BlendMode.screen);

    final scanY = (t * 2 % 1) * h;
    final scanRect = Rect.fromLTWH(0, scanY - 5, w, 10);
    canvas.drawRect(
      scanRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            Colors.transparent,
            AppColors.cyan.withValues(alpha: 0.20),
            Colors.transparent,
          ],
        ).createShader(scanRect),
    );

    final bandX = (t * 1.6 % 1) * (w * 2.2) - w * 1.1;
    canvas.save();
    canvas.rotate(-0.55);
    final bandRect = Rect.fromLTWH(bandX - w * 0.12, -h, w * 0.24, h * 3);
    canvas.drawRect(
      bandRect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            Colors.transparent,
            Colors.white.withValues(alpha: 0.22),
            Colors.transparent,
          ],
        ).createShader(bandRect),
    );
    canvas.restore();

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _ScanlinePainter oldDelegate) {
    return oldDelegate.t != t;
  }
}

class _HudPainter extends CustomPainter {
  _HudPainter(this.t);

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final center = Offset(w / 2, h / 2);
    final hudR = w * 0.44;
    final pulse = 0.5 + 0.5 * math.sin(t * _tau);

    final haloRect = Rect.fromCircle(center: center, radius: hudR * 1.28);
    canvas.drawCircle(
      center,
      hudR * 1.28,
      Paint()
        ..shader = RadialGradient(
          colors: [
            AppColors.cyan.withValues(alpha: 0.12),
            AppColors.primary.withValues(alpha: 0.06),
            Colors.transparent,
          ],
          stops: const [0.0, 0.45, 1.0],
        ).createShader(haloRect),
    );

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(t * _tau * 0.08);
    final spokePaint = Paint()
      ..color = AppColors.cyan.withValues(alpha: 0.06)
      ..strokeWidth = 0.7;
    for (var i = 0; i < 24; i++) {
      final a = (i / 24) * _tau;
      canvas.drawLine(
        Offset(math.cos(a) * hudR * 0.78, math.sin(a) * hudR * 0.78),
        Offset(math.cos(a) * hudR * 1.04, math.sin(a) * hudR * 1.04),
        spokePaint,
      );
    }
    canvas.restore();

    canvas.drawCircle(
      center,
      hudR,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8
        ..color = AppColors.cyan.withValues(alpha: 0.14),
    );

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(-t * _tau);
    final tickPaint = Paint()..strokeCap = StrokeCap.round;
    for (var i = 0; i < 72; i++) {
      final a = (i / 72) * _tau;
      final major = i % 6 == 0;
      tickPaint
        ..color = AppColors.cyan.withValues(alpha: major ? 0.32 : 0.13)
        ..strokeWidth = major ? 1.2 : 0.7;
      canvas.drawLine(
        Offset(math.cos(a) * hudR, math.sin(a) * hudR),
        Offset(
          math.cos(a) * hudR * (major ? 1.085 : 1.045),
          math.sin(a) * hudR * (major ? 1.085 : 1.045),
        ),
        tickPaint,
      );
    }
    canvas.restore();

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(t * _tau * 0.5);
    final dashPaint = Paint()
      ..color = AppColors.primary.withValues(alpha: 0.22)
      ..strokeWidth = 1.1
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 36; i++) {
      final a = (i / 36) * _tau;
      canvas.drawArc(
        Rect.fromCircle(center: Offset.zero, radius: hudR * 1.03),
        a,
        0.045,
        false,
        dashPaint,
      );
    }
    canvas.restore();

    final sweepRect = Rect.fromCircle(center: center, radius: hudR);
    canvas.drawCircle(
      center,
      hudR,
      Paint()
        ..shader = SweepGradient(
          colors: [
            AppColors.cyan.withValues(alpha: 0.18),
            AppColors.cyan.withValues(alpha: 0.0),
            Colors.transparent,
          ],
          stops: const [0.0, 0.16, 0.17],
          transform: GradientRotation(t * _tau),
        ).createShader(sweepRect),
    );

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(t * _tau * 0.75);
    final segPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..color = AppColors.cyan.withValues(alpha: 0.45);
    final segRect = Rect.fromCircle(center: Offset.zero, radius: hudR * 1.08);
    canvas.drawArc(segRect, -0.28, 0.32, false, segPaint);
    canvas.drawArc(segRect, math.pi - 0.28, 0.32, false, segPaint);
    canvas.restore();

    for (var k = 0; k < 2; k++) {
      final phase = (t + k * 0.5) % 1.0;
      final ringR = hudR * (1.0 + phase * 0.18);
      final alpha = (1 - phase) * 0.30;
      canvas.drawCircle(
        center,
        ringR,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0
          ..color = AppColors.cyan.withValues(alpha: alpha),
      );
    }

    canvas.save();
    canvas.translate(center.dx, center.dy);
    for (var i = 0; i < 3; i++) {
      final a = t * _tau + (i / 3) * _tau;
      final r = hudR * 1.02;
      final pos = Offset(math.cos(a) * r, math.sin(a) * r);
      canvas.drawCircle(
        pos,
        4.0,
        Paint()..color = AppColors.cyan.withValues(alpha: 0.10),
      );
      canvas.drawCircle(
        pos,
        1.6,
        Paint()..color = AppColors.cyan.withValues(alpha: 0.72),
      );
    }
    canvas.restore();

    final bracketPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4
      ..strokeCap = StrokeCap.round
      ..color = AppColors.cyan.withValues(alpha: 0.20 + 0.16 * pulse);
    final m = w * 0.02;
    final len = w * 0.085;
    final corners = [
      (Offset(m, m), 1.0, 1.0),
      (Offset(w - m, m), -1.0, 1.0),
      (Offset(m, h - m), 1.0, -1.0),
      (Offset(w - m, h - m), -1.0, -1.0),
    ];
    for (final corner in corners) {
      final p = corner.$1;
      canvas.drawLine(p, p + Offset(len * corner.$2, 0), bracketPaint);
      canvas.drawLine(p, p + Offset(0, len * corner.$3), bracketPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _HudPainter oldDelegate) {
    return oldDelegate.t != t;
  }
}
