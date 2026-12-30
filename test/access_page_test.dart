import 'package:firebase_auth/firebase_auth.dart' show FirebaseAuthException;
import 'package:flutter_test/flutter_test.dart';
import 'package:foodpoint/app/di/injection.dart';
import 'package:foodpoint/features/cloud/data/services.dart';
import 'package:foodpoint/features/cloud/presentation/shell.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mocktail/mocktail.dart';

class _Service extends Mock implements Services {}

void main() {
  late _Service service;
  setUp(() {
    service = _Service();
    di.registerSingleton<Services>(service);
    when(() => service.requestSms('+996100000000'))
        .thenAnswer((_) async => 'challenge');
    when(() => service.verify('challenge', '123456')).thenAnswer((_) async {});
  });
  tearDown(() => di.reset());
  Future<void> tap(WidgetTester t, String label) async {
    final f = find.text(label).last;
    await t.ensureVisible(f);
    await t.tap(f);
    await t.pumpAndSettle();
  }

  Future<void> start(WidgetTester t, {String? role}) async {
    await t.pumpWidget(const MaterialApp(home: Login()));
    if (role != null) await tap(t, role);
    await t.enterText(find.byType(TextField).first, '+996 100 000 000');
    await tap(t, 'Получить код');
  }

  testWidgets('Invalid SMS stays on code screen. Guest confirms PIN twice.', (
    t,
  ) async {
    when(() => service.verify('challenge', '000000'))
        .thenThrow(FirebaseAuthException(code: 'invalid-verification-code'));
    when(() => service.beginAccess('guest')).thenAnswer((_) async => true);
    when(() => service.finishAccess('guest', '', '654321', true))
        .thenAnswer((_) async {});
    await start(t);
    await t.enterText(find.byType(TextField).first, '000000');
    await tap(t, 'Подтвердить код');
    expect(find.textContaining('Неверный код'), findsOneWidget);
    verifyNever(() => service.beginAccess(any()));
    await t.enterText(find.byType(TextField).first, '123456');
    await tap(t, 'Подтвердить код');
    expect(find.text('Придумайте PIN'), findsOneWidget);
    await t.enterText(find.byType(TextField).first, '654321');
    await t.enterText(find.byType(TextField).last, '123456');
    await tap(t, 'Сохранить и войти');
    expect(find.textContaining('не совпадают'), findsOneWidget);
    verifyNever(() => service.finishAccess(any(), any(), any(), any()));
    await t.enterText(find.byType(TextField).last, '654321');
    await tap(t, 'Сохранить и войти');
    verify(() => service.finishAccess('guest', '', '654321', true)).called(1);
  });
  for (final entry in {
    'kitchen': 'Кухня',
    'admin': 'Администратор',
    'courier': 'Курьер',
  }.entries) {
    testWidgets(
      'Staff ${entry.key} requires SMS, assigned nick and personal password',
      (t) async {
        when(() => service.beginAccess(entry.key))
            .thenAnswer((_) async => false);
        when(
          () => service.finishAccess(
            entry.key,
            'operator',
            'test-only-value',
            false,
          ),
        ).thenAnswer((_) async {});
        await start(t, role: entry.value);
        await t.enterText(find.byType(TextField).first, '123456');
        await tap(t, 'Подтвердить код');
        await t.enterText(find.byType(TextField).first, 'operator');
        await t.enterText(find.byType(TextField).last, 'test-only-value');
        await tap(t, 'Войти');
        verify(
          () => service.finishAccess(
            entry.key,
            'operator',
            'test-only-value',
            false,
          ),
        ).called(1);
      },
    );
  }
}
