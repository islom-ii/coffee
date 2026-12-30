import 'package:material_ui/material_ui.dart';

enum UserRole {
  guest('Guest', Icons.person_outline),
  admin('Admin', Icons.admin_panel_settings_outlined),
  kitchen('Kitchen', Icons.soup_kitchen_outlined),
  courier('Courier', Icons.delivery_dining_outlined);

  final String title;
  final IconData icon;
  const UserRole(this.title, this.icon);
}

enum OrderStatus {
  sent('Sent'),
  accepted('Accepted'),
  cooking('Cooking'),
  ready('Ready'),
  onTheWay('On the way'),
  completed('Completed'),
  cancelled('Cancelled');

  final String title;
  const OrderStatus(this.title);
}
