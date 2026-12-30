import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:foodpoint/features/profile/presentation/pages/profile_tab_page.dart';
import 'package:qr_flutter/qr_flutter.dart';

void main() {
  testWidgets('Guest bonus QR opens on a small phone', (tester) async {
    tester.view.physicalSize = const Size(320, 570);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ProfileTabPage(
            onOpenSettings: () {},
            onOpenDeliveryAddress: () {},
            onLogout: () {},
          ),
        ),
      ),
    );
    await tester.tap(find.text('Карта гостя'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.byType(QrImageView), findsOneWidget);
    tester.view.physicalSize = const Size(570, 320);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
