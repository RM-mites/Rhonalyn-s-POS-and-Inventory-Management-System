import 'package:flutter/material.dart';
import 'package:postgres/postgres.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_widgets.dart';
import '../../models/user.dart';
import '../../repositories/auth_repository.dart';
import '../../state/auth_provider.dart';

class UsersPage extends StatefulWidget {
  const UsersPage({super.key});

  @override
  State<UsersPage> createState() => _UsersPageState();
}

class _UsersPageState extends State<UsersPage> {
  final _repository = AuthRepository();
  late Future<List<AppUser>> _future;

  @override
  void initState() {
    super.initState();
    _future = _repository.listUsers();
  }

  void _reload() {
    setState(() => _future = _repository.listUsers());
  }

  Future<void> _addStaff() async {
    final form = await showDialog<_StaffForm>(
      context: context,
      builder: (_) => const _StaffDialog(),
    );
    if (form == null) return;

    try {
      await _repository.createStaff(
        fullName: form.fullName,
        username: form.username,
        password: form.password,
        role: form.role,
        jobTitle: form.jobTitle,
        email: form.email,
        phone: form.phone,
      );
      if (!mounted) return;
      showSnack(context, 'Staff account created.');
      _reload();
    } on AuthException catch (error) {
      if (mounted) showSnack(context, error.message, error: true);
    } on PgException catch (error) {
      if (mounted) showSnack(context, error.message, error: true);
    } catch (error) {
      if (mounted) showSnack(context, 'Could not create account. $error', error: true);
    }
  }

  Future<void> _toggle(AppUser user, bool value) async {
    final currentUser = context.read<AuthProvider>().user!;
    if (user.userId == currentUser.userId) {
      showSnack(
        context,
        'You cannot deactivate your own account.',
        error: true,
      );
      return;
    }
    try {
      await _repository.setUserActive(user.userId, value);
      if (!mounted) return;
      showSnack(
        context,
        value ? '${user.fullName} is now active.' : '${user.fullName} was deactivated.',
      );
      _reload();
    } on PgException catch (error) {
      if (mounted) showSnack(context, error.message, error: true);
    } catch (error) {
      if (mounted) showSnack(context, 'Could not update account. $error', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = context.read<AuthProvider>().user!;
    return Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PageHeader(
            title: 'Users',
            subtitle: 'Manage staff access and customer accounts.',
            actions: [
              FilledButton.icon(
                onPressed: _addStaff,
                icon: const Icon(Icons.person_add_alt_1),
                label: const Text('Add staff'),
              ),
              OutlinedButton.icon(
                onPressed: _reload,
                icon: const Icon(Icons.refresh),
                label: const Text('Refresh'),
              ),
            ],
          ),
          Expanded(
            child: FutureBuilder<List<AppUser>>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting &&
                    !snapshot.hasData) {
                  return const LoadingView(message: 'Loading users…');
                }
                if (snapshot.hasError) {
                  return ErrorView(
                    message: 'Could not load users.\n${snapshot.error}',
                    onRetry: _reload,
                  );
                }
                final users = snapshot.data ?? const <AppUser>[];
                if (users.isEmpty) {
                  return const AppCard(
                    child: EmptyView(
                      icon: Icons.groups_outlined,
                      title: 'No users found',
                      message: 'Create the first staff account to get started.',
                    ),
                  );
                }
                return AppCard(
                  padding: EdgeInsets.zero,
                  child: TableSurface(
                    child: DataTable(
                      columnSpacing: 26,
                      horizontalMargin: 20,
                      headingRowColor: WidgetStatePropertyAll(
                        AppColors.cream.withValues(alpha: 0.6),
                      ),
                      columns: const [
                        DataColumn(label: Text('Name')),
                        DataColumn(label: Text('Username')),
                        DataColumn(label: Text('Role')),
                        DataColumn(label: Text('Job title')),
                        DataColumn(label: Text('Email')),
                        DataColumn(label: Text('Active')),
                      ],
                      rows: [
                        for (final user in users)
                          DataRow(
                            cells: [
                              DataCell(
                                Row(
                                  children: [
                                    Text(
                                      user.fullName,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.textDark,
                                      ),
                                    ),
                                    if (user.userId == currentUser.userId)
                                      const Padding(
                                        padding: EdgeInsets.only(left: 6),
                                        child: Text(
                                          '(you)',
                                          style: TextStyle(
                                            color: AppColors.textMuted,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              DataCell(Text(user.username)),
                              DataCell(
                                StatusPill(
                                  label: user.role.label,
                                  color: switch (user.role) {
                                    UserRole.admin => AppColors.blue,
                                    UserRole.employee => AppColors.brown,
                                    UserRole.customer => AppColors.textMuted,
                                  },
                                ),
                              ),
                              DataCell(Text(user.jobTitle?.label ?? '—')),
                              DataCell(Text(user.email ?? '—')),
                              DataCell(
                                Switch(
                                  value: user.isActive,
                                  onChanged: (value) => _toggle(user, value),
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _StaffForm {
  const _StaffForm({
    required this.fullName,
    required this.username,
    required this.password,
    required this.role,
    this.jobTitle,
    this.email,
    this.phone,
  });

  final String fullName;
  final String username;
  final String password;
  final UserRole role;
  final JobTitle? jobTitle;
  final String? email;
  final String? phone;
}

class _StaffDialog extends StatefulWidget {
  const _StaffDialog();

  @override
  State<_StaffDialog> createState() => _StaffDialogState();
}

class _StaffDialogState extends State<_StaffDialog> {
  final _formKey = GlobalKey<FormState>();
  final _fullName = TextEditingController();
  final _username = TextEditingController();
  final _password = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  UserRole _role = UserRole.employee;
  JobTitle _jobTitle = JobTitle.artisan;

  @override
  void dispose() {
    for (final controller in [
      _fullName,
      _username,
      _password,
      _email,
      _phone,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(
      _StaffForm(
        fullName: _fullName.text.trim(),
        username: _username.text.trim(),
        password: _password.text,
        role: _role,
        jobTitle: _role == UserRole.employee ? _jobTitle : null,
        email: _email.text,
        phone: _phone.text,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Add staff account'),
      content: SizedBox(
        width: 500,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _fullName,
                  decoration: const InputDecoration(labelText: 'Full name'),
                  validator: (value) =>
                      (value == null || value.trim().isEmpty)
                      ? 'Enter the full name'
                      : null,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _username,
                        decoration: const InputDecoration(
                          labelText: 'Username',
                        ),
                        validator: (value) {
                          final text = value?.trim() ?? '';
                          if (text.isEmpty) return 'Enter a username';
                          if (text.length < 4) {
                            return 'Use at least 4 characters';
                          }
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _password,
                        obscureText: true,
                        decoration: const InputDecoration(
                          labelText: 'Temporary password',
                        ),
                        validator: (value) {
                          if (value == null || value.isEmpty) {
                            return 'Set a password';
                          }
                          if (value.length < 6) {
                            return 'Use at least 6 characters';
                          }
                          return null;
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<UserRole>(
                        initialValue: _role,
                        decoration: const InputDecoration(labelText: 'Role'),
                        items: const [
                          DropdownMenuItem(
                            value: UserRole.admin,
                            child: Text('Admin'),
                          ),
                          DropdownMenuItem(
                            value: UserRole.employee,
                            child: Text('Employee'),
                          ),
                        ],
                        onChanged: (value) {
                          if (value != null) setState(() => _role = value);
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: DropdownButtonFormField<JobTitle>(
                        initialValue: _jobTitle,
                        decoration: const InputDecoration(
                          labelText: 'Job title',
                        ),
                        items: [
                          for (final job in JobTitle.values)
                            DropdownMenuItem(
                              value: job,
                              child: Text(job.label),
                            ),
                        ],
                        onChanged: _role == UserRole.employee
                            ? (value) {
                                if (value != null) {
                                  setState(() => _jobTitle = value);
                                }
                              }
                            : null,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _email,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(
                          labelText: 'Email (optional)',
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _phone,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                          labelText: 'Phone (optional)',
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const Text('Create account'),
        ),
      ],
    );
  }
}
