import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/app_colors.dart';
import '../../shared/widgets/wifex_animated_logo.dart';
import '../../shared/widgets/wifex_backdrop.dart';

const double _tau = math.pi * 2;

class BootSplashPage extends StatefulWidget {
  const BootSplashPage({super.key});

  @override
  State<BootSplashPage> createState() => _BootSplashPageState();
}

class _BootSplashPageState extends State<BootSplashPage>
    with SingleTickerProviderStateMixin {
  static const List<(double, String)> _steps = [
    (0.00, 'INICIALIZANDO NÚCLEO'),
    (0.16, 'CALIBRANDO SENSORES Wi-Fi'),
    (0.34, 'MAPEANDO INTERFACES DE REDE'),
    (0.52, 'SINCRONIZANDO TELEMETRIA'),
    (0.70, 'VALIDANDO MÓDULOS NATIVOS'),
    (0.86, 'MONTANDO PAINEL OPERACIONAL'),
    (0.96, 'SISTEMA PRONTO'),
  ];

  late final AnimationController _controller;
  bool _started = false;
  bool _exiting = false;
  int _stepIndex = 0;

  @override
  void initState() {
    super.initState();
    _controller =
        AnimationController(
            vsync: this,
            duration: const Duration(milliseconds: 3200),
          )
          ..addListener(_onTick)
          ..addStatusListener(_onStatus);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (MediaQuery.of(context).disableAnimations) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _controller.value = 1;
      });
    } else {
      _controller.forward();
    }
  }

  void _onTick() {
    if (!mounted) return;
    final value = _controller.value;
    var next = 0;
    for (var i = 0; i < _steps.length; i++) {
      if (value >= _steps[i].$1) next = i;
    }
    if (next != _stepIndex) {
      setState(() => _stepIndex = next);
    }
  }

  void _onStatus(AnimationStatus status) {
    if (status == AnimationStatus.completed) {
      _finish();
    }
  }

  Future<void> _finish() async {
    if (_exiting || !mounted) return;
    setState(() => _exiting = true);
    await Future<void>.delayed(const Duration(milliseconds: 420));
    if (!mounted) return;
    context.go('/');
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: WifexBackdrop(
        child: SafeArea(
          child: AnimatedOpacity(
            opacity: _exiting ? 0 : 1,
            duration: const Duration(milliseconds: 380),
            curve: Curves.easeOut,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final markSize = math.min(constraints.maxWidth * 0.58, 232.0);
                return Stack(
                  children: [
                    const Positioned(
                      top: 16,
                      left: 20,
                      right: 20,
                      child: _TopBar(),
                    ),
                    Center(
                      child: SingleChildScrollView(
                        padding: const EdgeInsets.symmetric(vertical: 64),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            WifexAnimatedLogo(size: markSize),
                            const SizedBox(height: 30),
                            _BootProgress(
                              controller: _controller,
                              status: _steps[_stepIndex].$2,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const Positioned(
                      bottom: 16,
                      left: 20,
                      right: 20,
                      child: _Footer(),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(
            color: AppColors.cyan,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: AppColors.cyan.withValues(alpha: 0.7),
                blurRadius: 6,
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        const Text(
          'WIFEX // BOOT SEQUENCE',
          style: TextStyle(
            fontSize: 9,
            fontWeight: FontWeight.w700,
            letterSpacing: 2.4,
            color: AppColors.textSecondary,
          ),
        ),
        const Spacer(),
        Text(
          '${AppConstants.buildLabel} · v${AppConstants.version}',
          style: const TextStyle(
            fontSize: 8.5,
            fontWeight: FontWeight.w600,
            letterSpacing: 1.4,
            color: AppColors.textMuted,
          ),
        ),
      ],
    );
  }
}

class _BootProgress extends StatelessWidget {
  const _BootProgress({required this.controller, required this.status});

  final AnimationController controller;
  final String status;

  @override
  Widget build(BuildContext context) {
    final width = math.min(MediaQuery.sizeOf(context).width * 0.72, 320.0);
    return SizedBox(
      width: width,
      child: AnimatedBuilder(
        animation: controller,
        builder: (context, _) {
          final value = controller.value;
          final percent = (value * 100)
              .clamp(0, 100)
              .toDouble()
              .toStringAsFixed(0)
              .padLeft(3, '0');
          final blink = 0.35 + 0.65 * ((math.sin(value * _tau * 6) + 1) / 2);

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    width: 5,
                    height: 5,
                    decoration: BoxDecoration(
                      color: AppColors.cyan.withValues(alpha: blink),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.cyan.withValues(alpha: 0.5 * blink),
                          blurRadius: 5,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      status,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.8,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                  Text(
                    '$percent%',
                    style: const TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.2,
                      color: AppColors.cyan,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 4,
                child: Row(
                  children: List.generate(32, (i) {
                    final threshold = (i + 1) / 32;
                    final active = value >= threshold;
                    final current = !active && value > i / 32;
                    return Expanded(
                      child: Container(
                        margin: EdgeInsets.only(right: i == 31 ? 0 : 2.5),
                        decoration: BoxDecoration(
                          color: active
                              ? AppColors.cyan
                              : current
                              ? AppColors.cyan.withValues(alpha: 0.45)
                              : AppColors.surfaceHigh,
                          borderRadius: BorderRadius.circular(1),
                          boxShadow: active
                              ? [
                                  BoxShadow(
                                    color: AppColors.cyan.withValues(
                                      alpha: 0.45,
                                    ),
                                    blurRadius: 4,
                                  ),
                                ]
                              : null,
                        ),
                      ),
                    );
                  }),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  const Icon(
                    Icons.shield_outlined,
                    size: 11,
                    color: AppColors.textMuted,
                  ),
                  const SizedBox(width: 5),
                  Text(
                    'DIAGNÓSTICO LOCAL · SEM CONTAS',
                    style: TextStyle(
                      fontSize: 7.5,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 1.3,
                      color: AppColors.textMuted.withValues(alpha: 0.9),
                    ),
                  ),
                  const Spacer(),
                  Text(
                    'WIFEX CORE',
                    style: TextStyle(
                      fontSize: 7.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.3,
                      color: AppColors.cyan.withValues(alpha: 0.55),
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer();

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(height: 1, color: AppColors.borderSoft),
        const SizedBox(height: 10),
        Row(
          children: [
            const Text(
              '© 2026 WIFEX',
              style: TextStyle(
                fontSize: 8,
                fontWeight: FontWeight.w600,
                letterSpacing: 1.4,
                color: AppColors.textMuted,
              ),
            ),
            const Spacer(),
            Text(
              AppConstants.tagline,
              style: TextStyle(
                fontSize: 8,
                fontWeight: FontWeight.w600,
                letterSpacing: 1.4,
                color: AppColors.textMuted.withValues(alpha: 0.8),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
