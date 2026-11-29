import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:wifex/core/theme/app_theme.dart';
import 'package:wifex/shared/widgets/wifex_logo.dart';

void main() {
  testWidgets('WIFEX logo renders the bundled brand asset', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: const Scaffold(body: Center(child: WifexLogo())),
      ),
    );

    expect(find.byKey(const ValueKey('wifex-logo')), findsOneWidget);
    expect(find.bySemanticsLabel('WIFEX'), findsOneWidget);
  });
}
