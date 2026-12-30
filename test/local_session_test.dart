import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/foundation.dart';
import 'package:foodpoint/core/auth/local_session.dart';
import 'package:foodpoint/core/auth/user_session.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test(
    'Guest survives restart and profile edits until explicit logout',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final session = ValueNotifier<UserProfileSession?>(null);
      var stop = restoreLocalGuest(prefs, session);
      Future<void> restart() async {
        stop();
        session.value = null;
        await prefs.reload();
        stop = restoreLocalGuest(prefs, session);
      }

      expect(session.value, isNull);
      session.value = const UserProfileSession(
        name: 'Али',
        phone: '+996700123456',
      );
      await restart();
      expect(session.value?.phone, '+996700123456');
      session.value = session.value!.copyWith(name: 'Алишер');
      await restart();
      expect(session.value?.name, 'Алишер');
      session.value = null;
      await restart();
      expect(session.value, isNull);
      session.value = const UserProfileSession(
        name: 'Admin',
        phone: '123',
        role: 'admin',
      );
      await restart();
      expect(session.value, isNull);
      stop();
      session.dispose();
    },
  );
}
