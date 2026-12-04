import '../core/utils/formatters.dart';

enum UserRole {
  admin,
  employee,
  customer;

  static UserRole fromDb(String? value) => switch (value) {
    'admin' => UserRole.admin,
    'employee' => UserRole.employee,
    _ => UserRole.customer,
  };

  String get label => switch (this) {
    UserRole.admin => 'Admin',
    UserRole.employee => 'Employee',
    UserRole.customer => 'Customer',
  };
}

enum JobTitle {
  artisan,
  auditorCashier,
  inventoryManager;

  static JobTitle? fromDb(String? value) => switch (value) {
    'artisan' => JobTitle.artisan,
    'auditor_cashier' => JobTitle.auditorCashier,
    'inventory_manager' => JobTitle.inventoryManager,
    _ => null,
  };

  String get dbValue => switch (this) {
    JobTitle.artisan => 'artisan',
    JobTitle.auditorCashier => 'auditor_cashier',
    JobTitle.inventoryManager => 'inventory_manager',
  };

  String get label => switch (this) {
    JobTitle.artisan => 'Artisan',
    JobTitle.auditorCashier => 'Auditor / Cashier',
    JobTitle.inventoryManager => 'Inventory Manager',
  };
}

class AppUser {
  const AppUser({
    required this.userId,
    required this.username,
    required this.fullName,
    required this.role,
    this.email,
    this.phone,
    this.jobTitle,
    this.isActive = true,
  });

  final int userId;
  final String username;
  final String fullName;
  final String? email;
  final String? phone;
  final UserRole role;
  final JobTitle? jobTitle;
  final bool isActive;

  factory AppUser.fromRow(Map<String, dynamic> row) {
    return AppUser(
      userId: Fmt.toInt(row['user_id']),
      username: row['username']?.toString() ?? '',
      fullName: row['full_name']?.toString() ?? '',
      email: row['email']?.toString(),
      phone: row['phone']?.toString(),
      role: UserRole.fromDb(row['role']?.toString()),
      jobTitle: JobTitle.fromDb(row['job_title']?.toString()),
      isActive: row['is_active'] == true,
    );
  }

  bool get isAdmin => role == UserRole.admin;
  bool get isEmployee => role == UserRole.employee;
  bool get isCustomer => role == UserRole.customer;

  bool get canManageUsers => isAdmin;
  bool get canManageInventory =>
      isAdmin || jobTitle == JobTitle.inventoryManager;
  bool get canReviewOrders =>
      isAdmin || jobTitle == JobTitle.auditorCashier;
  bool get isArtisan => jobTitle == JobTitle.artisan;
  bool get canApproveOrders =>
      isAdmin || jobTitle == JobTitle.auditorCashier;

  String get roleLabel => jobTitle?.label ?? role.label;
}
