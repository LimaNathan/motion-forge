import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:motion_forge/models/harness_info.dart';
import 'package:motion_forge/widgets/common/harness_icon.dart';

void main() {
  testWidgets('HarnessIcon renders SvgPicture for every HarnessKind',
      (tester) async {
    for (final kind in HarnessKind.values) {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HarnessIcon(kind: kind, size: 20),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final svgFinder = find.byType(SvgPicture);
      expect(svgFinder, findsOneWidget);

      final svgWidget = tester.widget<SvgPicture>(svgFinder);
      expect(svgWidget.width, 20);
      expect(svgWidget.height, 20);
      if (kind == HarnessKind.codex) {
        expect(
          svgWidget.colorFilter,
          const ColorFilter.mode(Colors.white, BlendMode.srcIn),
        );
      } else {
        expect(svgWidget.colorFilter, isNull);
      }
    }
  });
}
