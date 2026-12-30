import 'package:material_ui/material_ui.dart';

import '../auth/user_session.dart';
import '../localization/foodpoint_locale.dart';
import 'glass_widgets.dart';

class RoleLogoutAction extends StatelessWidget {
  final Future<void> Function()? onSignOut;
  final VoidCallback? onLoggedOut;

  const RoleLogoutAction({super.key, this.onLoggedOut, this.onSignOut});

  Future<void> _confirmAndLogout(BuildContext context) async {
    final strings = FoodPointStrings(foodPointLanguage.value);
    final role = currentUserSession.value?.role ?? 'guest';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => GlassDialog(
        title: Text(strings.logoutBtn),
        content: Text('${strings.confirmLogout} ($role)?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(strings.cancelBtn),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(strings.logoutBtn),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;
    try {
      await onSignOut?.call();
    } on Exception {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(strings.logoutFailed)));
      }
      return;
    }

    if (!context.mounted) return;
    currentUserSession.value = null;
    onLoggedOut?.call();
  }

  @override
  Widget build(BuildContext context) {
    final strings = FoodPointStrings(foodPointLanguage.value);
    return IconButton(
      tooltip: strings.logoutBtn,
      icon: const Icon(Icons.logout),
      onPressed: () => _confirmAndLogout(context),
    );
  }
}
