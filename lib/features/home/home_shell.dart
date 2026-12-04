import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../models/user.dart';
import '../../state/auth_provider.dart';
import '../customer/catalog_page.dart';
import '../inventory/materials_page.dart';
import '../inventory/products_page.dart';
import '../inventory/tools_page.dart';
import '../orders/orders_page.dart';
import '../users/users_page.dart';
import 'dashboard_page.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final user = context.read<AuthProvider>().user!;
    final items = _navItemsFor(user);

    if (_index >= items.length) _index = 0;
    final current = items[_index];

    return Scaffold(
      body: Row(
        children: [
          _Sidebar(
            user: user,
            items: items,
            index: _index,
            onSelect: (value) => setState(() => _index = value),
          ),
          Expanded(
            child: Column(
              children: [
                _TopBar(title: current.label, user: user),
                Expanded(
                  child: IndexedStack(
                    index: _index,
                    children: [
                      for (final item in items) item.page,
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<_NavItem> _navItemsFor(AppUser user) {
    final items = <_NavItem>[
      const _NavItem(
        label: 'Dashboard',
        icon: Icons.dashboard_outlined,
        page: DashboardPage(),
      ),
      const _NavItem(
        label: 'Orders',
        icon: Icons.assignment_outlined,
        page: OrdersPage(),
      ),
    ];

    if (user.isCustomer) {
      items.add(
        const _NavItem(
          label: 'Product catalog',
          icon: Icons.chair_outlined,
          page: CatalogPage(),
        ),
      );
    }

    if (user.canManageInventory) {
      items.addAll(const [
        _NavItem(
          label: 'Wood materials',
          icon: Icons.forest_outlined,
          page: MaterialsPage(),
        ),
        _NavItem(
          label: 'Products',
          icon: Icons.chair_outlined,
          page: ProductsPage(),
        ),
        _NavItem(
          label: 'Tools & equipment',
          icon: Icons.handyman_outlined,
          page: ToolsPage(),
        ),
      ]);
    }

    if (user.canManageUsers) {
      items.add(
        const _NavItem(
          label: 'Users',
          icon: Icons.groups_outlined,
          page: UsersPage(),
        ),
      );
    }

    return items;
  }
}

class _NavItem {
  const _NavItem({
    required this.label,
    required this.icon,
    required this.page,
  });

  final String label;
  final IconData icon;
  final Widget page;
}

class _Sidebar extends StatelessWidget {
  const _Sidebar({
    required this.user,
    required this.items,
    required this.index,
    required this.onSelect,
  });

  final AppUser user;
  final List<_NavItem> items;
  final int index;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 264,
      color: AppColors.blueDark,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 24, 20, 8),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.chair_outlined,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "Rhonalyn's",
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 16,
                          ),
                        ),
                        Text(
                          'Furniture Enterprises',
                          style: TextStyle(
                            color: AppColors.brownLight,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                itemCount: items.length,
                itemBuilder: (context, i) {
                  final item = items[i];
                  final selected = i == index;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Material(
                      color: selected
                          ? Colors.white.withValues(alpha: 0.12)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(10),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => onSelect(i),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 12,
                          ),
                          child: Row(
                            children: [
                              Icon(
                                item.icon,
                                size: 20,
                                color: selected
                                    ? AppColors.brownLight
                                    : Colors.white.withValues(alpha: 0.7),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Text(
                                  item.label,
                                  style: TextStyle(
                                    color: selected
                                        ? Colors.white
                                        : Colors.white.withValues(
                                            alpha: 0.75,
                                          ),
                                    fontWeight: selected
                                        ? FontWeight.w600
                                        : FontWeight.w400,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.07),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 18,
                          backgroundColor: AppColors.brown,
                          child: Text(
                            Fmt.initials(user.fullName),
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                user.fullName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13,
                                ),
                              ),
                              Text(
                                user.roleLabel,
                                style: const TextStyle(
                                  color: AppColors.brownLight,
                                  fontSize: 11.5,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: TextButton.icon(
                        onPressed: () => context.read<AuthProvider>().logout(),
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.white,
                          backgroundColor: Colors.white.withValues(alpha: 0.08),
                        ),
                        icon: const Icon(Icons.logout, size: 16),
                        label: const Text('Sign out'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.title, required this.user});

  final String title;
  final AppUser user;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 64,
      padding: const EdgeInsets.symmetric(horizontal: 28),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(bottom: BorderSide(color: Color(0xFFE7DDCF))),
      ),
      child: Row(
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: AppColors.textDark,
            ),
          ),
          const Spacer(),
          const Icon(
            Icons.calendar_today_outlined,
            size: 15,
            color: AppColors.textMuted,
          ),
          const SizedBox(width: 6),
          Text(
            Fmt.date(DateTime.now()),
            style: const TextStyle(color: AppColors.textMuted, fontSize: 12.5),
          ),
          const SizedBox(width: 24),
          CircleAvatar(
            radius: 16,
            backgroundColor: AppColors.blue.withValues(alpha: 0.12),
            child: Text(
              Fmt.initials(user.fullName),
              style: const TextStyle(
                color: AppColors.blue,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                user.fullName,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 12.5,
                  color: AppColors.textDark,
                ),
              ),
              Text(
                user.roleLabel,
                style: const TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
