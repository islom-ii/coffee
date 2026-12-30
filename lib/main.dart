import 'dart:io';

import 'features/lan/profile_orders.dart';

import 'core/widgets/foodpoint_intro.dart';
import 'core/auth/local_session.dart';
import 'core/auth/local_access.dart';
import 'core/auth/user_session.dart';

import 'package:foodpoint/core/cafe_store.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await cafe.load();

  if (Platform.isIOS || Platform.isAndroid) {
    await LocalAccounts.restoreGuest();
  } else if (!Platform.isMacOS) {
    restoreLocalGuest(cafe.prefs!, currentUserSession);
  }
  await service.start((id, secret) async {
    final row = LocalAccounts.all[LocalAccounts.normalize(id)];
    if (row == null || !['courier', 'kitchen'].contains(row['role'])) {
      throw const FormatException();
    }
    return LocalAccounts.login(id, secret, area: LoginArea.staff);
  });
  runApp(const MainApp());
}

class MainApp extends StatefulWidget {
  const MainApp({super.key});
  @override
  State<MainApp> createState() => _MainAppState();
}

class _MainAppState extends State<MainApp> {
  bool showing = true;

  @override
  Widget build(BuildContext context) {
    final reduced = MediaQuery.disableAnimationsOf(context);
    return Stack(
      fit: StackFit.expand,
      alignment: Alignment.center,
      children: [
        const FoodPointApp(),
        if (showing)
          FoodPointIntro(
            reduced: reduced,
            onDone: () => setState(() => showing = false),
          ),
      ],
    );
  }
}
