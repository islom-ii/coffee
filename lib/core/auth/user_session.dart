import 'package:material_ui/material_ui.dart';

class UserProfileSession {
  final String name;
  final String phone;
  final String? login;
  String get accountId => phone.isNotEmpty ? phone : 'user:$login';
  String get identifier => login ?? phone;

  final String role;
  final String branchId;
  final int bonusBalance;

  const UserProfileSession({
    required this.name,
    required this.phone,
    this.login,
    this.role = 'guest',
    this.branchId = 'osh_center',
    this.bonusBalance = 450,
  });

  UserProfileSession copyWith({
    String? name,
    String? phone,
    String? role,
    String? branchId,
    int? bonusBalance,
  }) {
    return UserProfileSession(
      name: name ?? this.name,
      phone: phone ?? this.phone,
      login: login,
      role: role ?? this.role,
      branchId: branchId ?? this.branchId,
      bonusBalance: bonusBalance ?? this.bonusBalance,
    );
  }
}

final ValueNotifier<UserProfileSession?> currentUserSession =
    ValueNotifier<UserProfileSession?>(null);
