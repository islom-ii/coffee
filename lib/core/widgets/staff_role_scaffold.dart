import 'package:material_ui/material_ui.dart';

import '../auth/user_session.dart';
import 'role_logout_action.dart';

class StaffRoleScaffold extends StatelessWidget {
  final String title;
  final Future<void> Function()? onSignOut;
  final VoidCallback? onLoggedOut;
  final List<Widget> extraActions;
  final Widget body;
  final Widget? bottomNavigationBar;

  const StaffRoleScaffold({
    super.key,
    required this.title,
    this.onLoggedOut,
    required this.body,
    this.onSignOut,
    this.extraActions = const [],
    this.bottomNavigationBar,
  });

  @override
  Widget build(BuildContext context) {
    final role = currentUserSession.value?.role ?? 'staff';
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title),
            Text(
              role.toUpperCase(),
              style: TextStyle(
                fontSize: 11,
                color: Theme.of(context).colorScheme.onSurface
                    .withValues(alpha: 0.65),
              ),
            ),
          ],
        ),
        actions: [
          ...extraActions,
          RoleLogoutAction(onSignOut: onSignOut, onLoggedOut: onLoggedOut),
        ],
      ),
      body: body,
      bottomNavigationBar: bottomNavigationBar,
    );
  }
}
