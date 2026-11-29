import 'package:flutter/material.dart';

import '../../core/constants/app_constants.dart';

class WifexLogo extends StatelessWidget {
  const WifexLogo({super.key, this.compact = false, this.iconSize = 44});

  final bool compact;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final size = compact ? iconSize * 0.74 : iconSize;
    return Semantics(
      label: AppConstants.appName,
      image: true,
      child: Image.asset(
        'assets/branding/wifex_mark_1024.png',
        key: const ValueKey('wifex-logo'),
        width: size,
        height: size,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.high,
        gaplessPlayback: true,
      ),
    );
  }
}
