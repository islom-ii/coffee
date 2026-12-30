import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'user_session.dart';

// Only for the local guest app. Never persist staff privileges or credentials.
VoidCallback restoreLocalGuest(
  SharedPreferences prefs,
  ValueNotifier<UserProfileSession?> session,
) {
  const key = 'foodpoint.guest.v1';
  final raw = prefs.get(key);
  UserProfileSession? guest;
  if (raw is String) {
    try {
      if (jsonDecode(raw) case {'name': String name, 'phone': String phone}
          when name.trim().isNotEmpty && phone.trim().isNotEmpty) {
        guest = UserProfileSession(name: name, phone: phone);
      }
    } on FormatException {
      // An incomplete record should return to registration.
    }
  }
  session.value = guest;
  if (raw != null && guest == null) prefs.remove(key);
  void save() {
    final value = session.value;
    if (value == null || value.role != 'guest') {
      prefs.remove(key);
    } else {
      prefs.setString(
        key,
        jsonEncode({'name': value.name, 'phone': value.phone}),
      );
    }
  }

  session.addListener(save);
  return () => session.removeListener(save);
}
