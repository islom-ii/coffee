import 'dart:io';

import 'package:flutter/services.dart';
import 'package:foodpoint/app.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:foodpoint/core/auth/local_access.dart';
import 'package:foodpoint/core/auth/user_session.dart';
import 'package:foodpoint/core/cafe_store.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  bool owner = false;
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    cafe.prefs = await SharedPreferences.getInstance();
    currentUserSession.value = null;
    cafe.data = {};
    owner = false;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          LocalAccounts.channel,
          (call) async => call.method == 'owner'
              ? owner
              : call.arguments['password'].toString().hashCode.toString(),
        );
  });
  const password = 'private-test-password';
  test('Owner approval, staff creation, unique roles and login', () async {
    Future<void> admin() =>
        LocalAccounts.create(LocalAccounts.owner, 'Admin', password, 'admin');
    Future<void> cook() =>
        LocalAccounts.create('chef_foodpoint', 'Chef', password, 'kitchen');
    await expectLater(admin(), throwsA(isA<String>()));
    await expectLater(cook(), throwsA(isA<String>()));
    owner = true;
    await admin();
    await expectLater(admin(), throwsA(isA<String>()));
    currentUserSession.value = await LocalAccounts.login(
      LocalAccounts.owner,
      password,
      area: LoginArea.staff,
    );
    await cook();
    await expectLater(cook(), throwsA(isA<String>()));
    await LocalAccounts.create(
      'courier_foodpoint',
      'Courier',
      'another-secret',
      'courier',
    );
    currentUserSession.value = null;
    await expectLater(
      LocalAccounts.login('chef_foodpoint', 'wrong', area: LoginArea.staff),
      throwsA(isA<String>()),
    );
    expect(
      (await LocalAccounts.login(
        'chef_foodpoint',
        password,
        area: LoginArea.staff,
      )).role,
      'kitchen',
    );
    expect(
      (await LocalAccounts.login(
        'courier_foodpoint',
        'another-secret',
        area: LoginArea.staff,
      )).role,
      'courier',
    );
    expect(cafe.prefs!.getString(LocalAccounts.key), isNot(contains(password)));
  });
  test('Guest password is required and guest cannot create staff', () async {
    const id = 'guest_test';
    await LocalAccounts.create(id, 'Guest', password, 'guest');
    currentUserSession.value = await LocalAccounts.login(id, password);
    await expectLater(
      LocalAccounts.create('chef', 'Chef', password, 'kitchen'),
      throwsA(isA<String>()),
    );
    await LocalAccounts.logout();
    final original = LocalAccounts.all;
    for (var i = 0; i < 12; i++) {
      await expectLater(
        LocalAccounts.login(id, '123455'),
        throwsA('Неверный логин или пароль'),
      );
    }
    expect(LocalAccounts.all, original);
    expect(currentUserSession.value, isNull);
    expect((await LocalAccounts.login(id, password)).role, 'guest');
  });
  test('Old retry timers never block a valid login for any role', () async {
    for (final role in ['guest', 'admin', 'kitchen', 'courier']) {
      final area = role == 'guest' ? LoginArea.guest : LoginArea.staff;
      final id = role == 'admin' ? LocalAccounts.owner : 'test_$role';
      final profile = {
        'name': 'Test',
        'role': role,
        'salt': 'old',
        'hash': await LocalAccounts.derive(password, 'old'),
        'linkedPhone': '',
      };
      await LocalAccounts.save({
        id: {
          ...profile,
          'errors': 4,
          'until': DateTime.now()
              .add(const Duration(hours: 1))
              .millisecondsSinceEpoch,
        },
      });
      for (var i = 0; i < 6; i++) {
        await expectLater(
          LocalAccounts.login(id, 'wrong', area: area),
          throwsA('Неверный логин или пароль'),
        );
      }
      final user = await LocalAccounts.login(id, password, area: area);
      expect(user.role, role);
      expect(LocalAccounts.all[id], profile);
    }
  });
  test('Every local role can create and reuse a short password', () async {
    owner = true;
    const admin = LocalAccounts.owner;
    await LocalAccounts.create(admin, 'Admin', '7', 'admin');
    currentUserSession.value = await LocalAccounts.login(
      admin,
      '7',
      area: LoginArea.staff,
    );
    expect(currentUserSession.value?.role, 'admin');
    await LocalAccounts.create('cook', 'Chef', 'аб', 'kitchen');
    await LocalAccounts.create('driver', 'Courier', '1234', 'courier');
    await LocalAccounts.logout();
    await LocalAccounts.create('guest1', 'Guest', 'x', 'guest');
    final saved = cafe.prefs!.getString(LocalAccounts.key)!;
    SharedPreferences.setMockInitialValues({LocalAccounts.key: saved});
    cafe.prefs = await SharedPreferences.getInstance();
    for (final (id, secret, role) in [
      (admin, '7', 'admin'),
      ('cook', 'аб', 'kitchen'),
      ('driver', '1234', 'courier'),
      ('guest1', 'x', 'guest'),
    ]) {
      final area = role == 'guest' ? LoginArea.guest : LoginArea.staff;
      await expectLater(
        LocalAccounts.login(id, 'wrong', area: area),
        throwsA('Неверный логин или пароль'),
      );
      final session = await LocalAccounts.login(id, secret, area: area);
      expect(session.role, role);
    }
  });
  test('Blank and oversized local passwords still fail validation', () async {
    for (final secret in ['', '   ']) {
      await expectLater(
        LocalAccounts.create('guest1', 'Guest', secret, 'guest'),
        throwsA('Введите пароль'),
      );
    }
    await expectLater(
      LocalAccounts.create('guest1', 'Guest', 'x' * 129, 'guest'),
      throwsA(contains('128')),
    );
    expect(LocalAccounts.all, isEmpty);
    await LocalAccounts.create('guest1', 'Guest', 'x' * 128, 'guest');
    expect((await LocalAccounts.login('guest1', 'x' * 128)).role, 'guest');
  });
  test('Passwords remain exact, including spaces and punctuation', () async {
    const exact = '  Секрет--пароль!  ';
    await LocalAccounts.create('aliya', 'Алия', exact, 'guest');
    await expectLater(
      LocalAccounts.login('aliya', exact.trim()),
      throwsA(isA<String>()),
    );
    await expectLater(
      LocalAccounts.login('aliya', '$exact '),
      throwsA(contains('пробелы')),
    );
    expect((await LocalAccounts.login('aliya', exact)).role, 'guest');
  });
  test(
    'Admin recovery requires an existing admin, owner verification and logout',
    () async {
      const id = LocalAccounts.owner;
      const replacement = '9281';
      owner = true;
      await expectLater(
        LocalAccounts.resetOwnerPassword(replacement),
        throwsA(isA<String>()),
      );
      expect(LocalAccounts.all, isEmpty);
      await LocalAccounts.create(id, 'Admin', password, 'admin');
      currentUserSession.value = await LocalAccounts.login(
        id,
        password,
        area: LoginArea.staff,
      );
      await LocalAccounts.create('cook', 'Chef', password, 'kitchen');
      final before = LocalAccounts.all;
      await expectLater(
        LocalAccounts.resetOwnerPassword(replacement),
        throwsA(isA<String>()),
      );
      await LocalAccounts.logout();
      await expectLater(
        LocalAccounts.resetOwnerPassword('  '),
        throwsA('Введите пароль'),
      );
      owner = false;
      await expectLater(
        LocalAccounts.resetOwnerPassword(replacement),
        throwsA(contains('Подтвердите')),
      );
      expect(LocalAccounts.all, before);
      expect(
        (await LocalAccounts.login(id, password, area: LoginArea.staff)).role,
        'admin',
      );
      owner = true;
      await LocalAccounts.resetOwnerPassword(replacement);
      expect(LocalAccounts.all['cook'], before['cook']);
      expect(LocalAccounts.all[id]['salt'], isNot(before[id]['salt']));
      expect(LocalAccounts.all[id]['name'], before[id]['name']);
      await expectLater(
        LocalAccounts.login(id, password, area: LoginArea.staff),
        throwsA('Неверный логин или пароль'),
      );
      expect(
        (await LocalAccounts.login(
          id,
          replacement,
          area: LoginArea.staff,
        )).role,
        'admin',
      );
    },
  );
  test(
    'Guest login is unique, case insensitive and cannot take staff logins',
    () async {
      for (final id in LocalAccounts.reserved) {
        await expectLater(
          LocalAccounts.create(id.toUpperCase(), 'A', password, 'guest'),
          throwsA(isA<String>()),
        );
      }
      await LocalAccounts.create('Алия17', 'Алия', password, 'guest');
      await expectLater(
        LocalAccounts.create('алия17', 'A', password, 'guest'),
        throwsA(isA<String>()),
      );
      final user = await LocalAccounts.login(' АЛИЯ17 ', password);
      expect(user.accountId, 'user:алия17');
      expect(user.role, 'guest');
      expect(user.phone, isEmpty);
      currentUserSession.value = user;
      cafe.member['name'] = 'Алия К.';
      expect((await LocalAccounts.login('алия17', password)).name, 'Алия К.');
    },
  );
  test('Existing phone and PIN still unlock the same Mac guest', () async {
    const id = '+996123456789';
    await LocalAccounts.save({
      id: {
        'role': 'guest',
        'salt': 'old',
        'name': 'Алия',
        'hash': await LocalAccounts.derive('456789', 'old'),
      },
    });
    final legacy = await LocalAccounts.login('+996 123 456 789', '456789');
    expect(legacy.accountId, id);
    expect(legacy.login, isNull);
    expect(legacy.role, 'guest');
  });
  test('Transfer of the last local profile requires device ownership and can only happen once', () async {
    await cafe.prefs!.setString(
      'foodpoint.guest.v1',
      '{"name":"Алия","phone":"+996123456789"}',
    );
    Future<void> transfer() => LocalAccounts.create(
      'aliya',
      'Алия',
      password,
      'guest',
      linkLegacy: true,
    );
    await expectLater(transfer(), throwsA(isA<String>()));
    owner = true;
    await transfer();
    final user = await LocalAccounts.login('aliya', password);
    expect(user.accountId, '+996123456789');
    expect(user.identifier, 'aliya');
    expect(LocalAccounts.legacyProfile, isNull);
  });
  testWidgets(
    'Guest has login and registration without SMS or staff role selection.',
    (t) async {
      t.view.physicalSize = const Size(375, 720);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      Future<void> tap(String text) async {
        final f = find.text(text).last;
        await t.ensureVisible(f);
        await t.pumpAndSettle();
        await t.tap(f);
        await t.pumpAndSettle();
      }

      Future<void> type(String label, String value) async {
        await t.enterText(find.byKey(ValueKey(label)), value);
      }

      await t.pumpWidget(const MaterialApp(home: LocalLogin()));
      await t.pumpAndSettle();
      expect(find.byType(TextField), findsNWidgets(2));
      expect(find.textContaining('SMS'), findsNothing);
      expect(find.text('Телефон'), findsNothing);
      expect(find.text('Кухня'), findsNothing);
      await tap('Регистрация гостя');
      await type('Логин', 'aliya');
      await type('Пароль', password);
      await type('Повторите пароль', 'wrong');
      await tap('Создать профиль');
      expect(find.text('Пароли не совпадают'), findsOneWidget);
      expect(LocalAccounts.all, isEmpty);
      await type('Повторите пароль', password);
      await tap('Создать профиль');
      expect(currentUserSession.value?.login, 'aliya');
      await LocalAccounts.logout();
      await tap('Вернуться ко входу');
      await type('Логин', 'aliya');
      await type('Пароль', 'wrong');
      await tap('Войти');
      expect(currentUserSession.value, isNull);
      expect(find.text('Неверный логин или пароль'), findsOneWidget);
      await type('Пароль', password);
      await t.pump();
      expect(find.text('Неверный логин или пароль'), findsNothing);
      await tap('Войти');
      expect(currentUserSession.value?.role, 'guest');
    },
  );

  testWidgets(
    'Admin recovery asks the device owner before saving and signing in',
    (t) async {
      owner = true;
      await LocalAccounts.create(
        LocalAccounts.owner,
        'Admin',
        password,
        'admin',
      );
      owner = false;
      await t.pumpWidget(const MaterialApp(home: LocalLogin()));
      Future<void> tap(String label) async {
        final target = find.text(label);
        await t.ensureVisible(target);
        await t.pumpAndSettle();
        await t.tap(target);
        await t.pumpAndSettle();
      }

      const reset = 'Забыли пароль администратора?';
      const apply = 'Сменить пароль и войти';
      const replacement = '4928';
      expect(find.text(reset), findsNothing);
      await tap('Сотрудник');
      await tap(reset);
      expect(find.textContaining('от 12'), findsNothing);
      final login = t.widget<TextField>(find.byKey(const ValueKey('Логин')));
      expect(login.readOnly, isTrue);
      expect(login.controller!.text, LocalAccounts.owner);
      await t.enterText(find.byKey(const ValueKey('Пароль')), replacement);
      await t.enterText(
        find.byKey(const ValueKey('Повторите пароль')),
        'wrong',
      );
      await tap(apply);
      expect(find.text('Пароли не совпадают'), findsOneWidget);
      await t.enterText(
        find.byKey(const ValueKey('Повторите пароль')),
        replacement,
      );
      await tap(apply);
      expect(currentUserSession.value, isNull);
      expect(find.textContaining('Подтвердите смену пароля'), findsOneWidget);
      owner = true;
      await tap(apply);
      expect(currentUserSession.value?.login, LocalAccounts.owner);
      expect(currentUserSession.value?.role, 'admin');
    },
  );

  testWidgets(
    'Locked admin can fix a typo and submit again from the keyboard',
    (t) async {
      t.view.physicalSize = const Size(320, 568);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      owner = true;
      await LocalAccounts.create(
        LocalAccounts.owner,
        'Admin',
        password,
        'admin',
      );
      final rows = LocalAccounts.all;
      rows[LocalAccounts.owner]['until'] = DateTime.now()
          .add(const Duration(minutes: 15))
          .millisecondsSinceEpoch;
      rows[LocalAccounts.owner]['errors'] = 4;
      await LocalAccounts.save(rows);
      owner = false;
      await t.pumpWidget(const MaterialApp(home: LocalLogin()));
      await t.tap(find.text('Сотрудник'));
      await t.pumpAndSettle();
      final login = find.byKey(const ValueKey('Логин'));
      final secret = find.byKey(const ValueKey('Пароль'));
      await t.enterText(login, ' ADMIN_FOODPOINT ');
      await t.enterText(secret, 'wrong');
      await t.testTextInput.receiveAction(TextInputAction.done);
      await t.pumpAndSettle();
      expect(find.text('Неверный логин или пароль'), findsOneWidget);
      expect(currentUserSession.value, isNull);
      await t.enterText(secret, password);
      await t.pump();
      expect(find.text('Неверный логин или пароль'), findsNothing);
      await t.testTextInput.receiveAction(TextInputAction.done);
      await t.pumpAndSettle();
      expect(currentUserSession.value?.role, 'admin');
      expect(LocalAccounts.all[LocalAccounts.owner], isNot(contains('until')));
    },
  );

  testWidgets(
    'Guest and staff credentials only work through the matching tab',
    (t) async {
      owner = true;
      await LocalAccounts.create('aliya', 'Алия', password, 'guest');
      await LocalAccounts.create(
        LocalAccounts.owner,
        'Admin',
        password,
        'admin',
      );
      await t.pumpWidget(const MaterialApp(home: LocalLogin()));
      Future<void> tap(String text) async {
        final f = find.text(text);
        await t.ensureVisible(f);
        await t.pumpAndSettle();
        await t.tap(f);
        await t.pumpAndSettle();
      }

      Future<void> enter(String id) async {
        await t.enterText(find.byKey(const ValueKey('Логин')), id);
        await t.enterText(find.byKey(const ValueKey('Пароль')), password);
        await tap('Войти');
      }

      expect(find.text('Настроить администратора'), findsNothing);
      await enter(LocalAccounts.owner);
      expect(currentUserSession.value, isNull);
      expect(find.textContaining('выберите «Сотрудник»'), findsOneWidget);
      await tap('Сотрудник');
      expect(find.text('Регистрация гостя'), findsNothing);
      expect(find.text('Настроить администратора'), findsNothing);
      expect(find.textContaining('выберите «Сотрудник»'), findsNothing);
      for (final field in t.widgetList<TextField>(find.byType(TextField))) {
        expect(field.controller!.text, isEmpty);
      }
      await enter('aliya');
      expect(currentUserSession.value, isNull);
      expect(find.textContaining('выберите «Гость»'), findsOneWidget);
      await enter(LocalAccounts.owner);
      expect(currentUserSession.value?.role, 'admin');
    },
  );

  testWidgets(
    'Administrator provisions both staff profiles and each can sign in',
    (t) async {
      t.view.physicalSize = const Size(390, 844);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.resetPhysicalSize);
      addTearDown(t.view.resetDevicePixelRatio);
      Future<void> tap(String text) async {
        final f = find.text(text).last;
        await t.ensureVisible(f);
        await t.pumpAndSettle();
        await t.tap(f);
        await t.pumpAndSettle();
      }

      Future<void> setField(String label, String value) =>
          t.enterText(find.byKey(ValueKey(label)), value);
      await t.pumpWidget(const FoodPointApp(isHolidayThemeEnabled: false));
      await t.pumpAndSettle();
      expect(find.text('Настроить администратора'), findsNothing);
      await tap('Сотрудник');
      expect(find.text('Регистрация гостя'), findsNothing);
      await tap('Настроить администратора');
      await tap('Вернуться ко входу');
      expect(find.text('Регистрация гостя'), findsNothing);
      await tap('Настроить администратора');
      await setField('Пароль', password);
      await setField('Повторите пароль', password);
      await tap('Создать профиль');
      expect(currentUserSession.value, isNull);
      expect(LocalAccounts.all, isEmpty);
      owner = true;
      await tap('Создать профиль');
      expect(currentUserSession.value?.role, 'admin');
      await tap('Сотрудники');
      for (final (title, name, login) in [
        ('Повар', 'Айжан', 'cook_1'),
        ('Курьер', 'Улан', 'courier_1'),
      ]) {
        await tap(title);
        final fields = find.byType(TextField);
        await t.enterText(fields.at(0), name);
        await t.enterText(fields.at(1), login);
        await t.enterText(fields.at(2), password);
        await t.enterText(fields.at(3), password);
        await tap('Создать профиль');
        expect(LocalAccounts.all[login]['name'], name);
      }
      await t.pageBack();
      await t.pumpAndSettle();
      await LocalAccounts.logout();
      await t.pumpAndSettle();
      await t.pumpWidget(const MaterialApp(home: LocalLogin()));
      await t.pumpAndSettle();
      for (final (login, role) in [
        ('cook_1', 'kitchen'),
        ('courier_1', 'courier'),
      ]) {
        await tap('Гость');
        await setField('Логин', login);
        await setField('Пароль', password);
        await tap('Войти');
        expect(currentUserSession.value, isNull);
        await tap('Сотрудник');
        expect(find.text('Настроить администратора'), findsNothing);
        expect(find.text('Регистрация гостя'), findsNothing);
        await setField('Логин', login);
        await setField('Пароль', password);
        await tap('Войти');
        expect(currentUserSession.value?.role, role);
        await LocalAccounts.logout();
      }
    },
    skip: !Platform.isMacOS,
  );

  testWidgets('Local startup displays the login form on a phone', (t) async {
    t.view.physicalSize = const Size(390, 844);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.resetPhysicalSize);
    addTearDown(t.view.resetDevicePixelRatio);
    const capture = bool.fromEnvironment('CAPTURE');
    if (capture) {
      final dir =
          "${Platform.environment['FLUTTER_ROOT']!}/bin/cache/artifacts/material_fonts";
      for (final pair in [
        ('Roboto', 'Roboto-Regular.ttf'),
        ('MaterialIcons', 'MaterialIcons-Regular.otf'),
      ]) {
        final loader = FontLoader(pair.$1)
          ..addFont(
            Future.value(
              ByteData.sublistView(File('$dir/${pair.$2}').readAsBytesSync()),
            ),
          );
        await loader.load();
      }
    }
    final key = GlobalKey();
    await t.pumpWidget(RepaintBoundary(key: key, child: const FoodPointApp()));
    await t.pump(const Duration(milliseconds: 450));
    expect(find.byType(LocalLogin), findsOneWidget);
    expect(find.text('Войти').hitTestable(), findsOneWidget);
    if (capture) {
      await t.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 400)),
      );
      await t.pump();
      await expectLater(
        find.byKey(key),
        matchesGoldenFile('../docs/screens/local-login.png'),
      );
      await t.tap(find.text('Сотрудник'));
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      await expectLater(
        find.byKey(key),
        matchesGoldenFile('../docs/screens/local-staff.png'),
      );
    }
    await t.pumpWidget(const SizedBox.shrink());
  }, skip: !Platform.isMacOS);
}
