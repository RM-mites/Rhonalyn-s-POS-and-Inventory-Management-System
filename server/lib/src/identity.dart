import 'api_exception.dart';

class SessionIdentity {
  const SessionIdentity({
    required this.profileId,
    required this.email,
    required this.role,
    required this.dbRoleName,
  });

  final String profileId;
  final String email;
  final String role;
  final String dbRoleName;

  bool get isAdmin => role == 'admin';
  bool get isCashier => role == 'cashier';
  bool get isInventoryManager => role == 'inventory_manager';
  bool get canSell => isAdmin || isCashier;
  bool get canManageInventory => isAdmin || isInventoryManager;

  void requireAdmin() {
    if (!isAdmin) throw ApiException.forbidden('Only admins can do that.');
  }

  void requireCashier() {
    if (!canSell) {
      throw ApiException.forbidden('Only cashiers or admins can do that.');
    }
  }

  void requireInventory() {
    if (!canManageInventory) {
      throw ApiException.forbidden(
        'Only inventory managers or admins can do that.',
      );
    }
  }
}
