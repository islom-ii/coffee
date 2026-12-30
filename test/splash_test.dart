import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/widgets.dart';
import 'package:foodpoint/main.dart';
import 'package:foodpoint/core/widgets/foodpoint_intro.dart';
import 'package:foodpoint/features/auth/presentation/pages/auth_register_page.dart';

void main() {
  testWidgets(
    'Launch logo stays for three seconds and clears for registration',
    (tester) async {
      final logo = find.byType(FoodPointIntro);
      await tester.pumpWidget(const MainApp());
      expect(logo, findsOneWidget);
      await tester.pump(const Duration(milliseconds: 2900));
      expect(logo, findsOneWidget);
      await tester.pump(const Duration(milliseconds: 130));
      await tester.pump();
      expect(logo, findsNothing);
      expect(find.byType(AuthRegisterPage), findsOneWidget);
    },
  );
  if (const bool.fromEnvironment('PREVIEW_INTRO')) {
    testWidgets('Render intro', (tester) async {
      final loader = FontLoader('Roboto')
        ..addFont(
          Future.value(
            ByteData.sublistView(
              File(
                "${Platform.environment['FLUTTER_ROOT']!}/bin/cache/artifacts/material_fonts/Roboto-Bold.ttf",
              ).readAsBytesSync(),
            ),
          ),
        );
      await loader.load();
      const key = ValueKey('capture');
      await tester.pumpWidget(
        Center(
          child: SizedBox(
            width: 375,
            height: 365,
            child: RepaintBoundary(
              key: key,
              child: ColoredBox(
                color: const Color(0xff0a0a0a),
                child: FoodPointIntro(reduced: false, onDone: () {}),
              ),
            ),
          ),
        ),
      );
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.byKey(key),
      );
      Future<void> save(String path, double ratio) async {
        await tester.runAsync(() async {
          final frame = await boundary.toImage(pixelRatio: ratio);
          final data = await frame.toByteData(format: ui.ImageByteFormat.png);
          await File(path).writeAsBytes(data!.buffer.asUint8List());
          frame.dispose();
        });
      }

      for (int i = 0; i < 60; i++) {
        if (i > 0) await tester.pump(const Duration(milliseconds: 50));
        if (i == 0) {
          for (int n = 1; n <= 3; n++) {
            await save("/private/tmp/launch-$n.png", n.toDouble());
          }
        }
        await save('/private/tmp/intro-$i.png', 1);
      }
    });
  }
}
