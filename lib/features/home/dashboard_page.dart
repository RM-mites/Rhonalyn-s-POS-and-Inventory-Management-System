import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_widgets.dart';
import '../../models/inventory.dart';
import '../../models/order.dart';
import '../../repositories/dashboard_repository.dart';
import '../../repositories/inventory_repository.dart';
import '../../repositories/order_repository.dart';
import '../../state/auth_provider.dart';
import '../orders/order_detail_page.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  final _dashboard = DashboardRepository();
  final _inventory = InventoryRepository();
  final _orders = OrderRepository();

  late Future<_DashboardData> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_DashboardData> _load() async {
    final user = context.read<AuthProvider>().user!;
    if (user.isCustomer) {
      final customerId = await _orders.customerIdForUser(user.userId);
      if (customerId == null) {
        throw Exception('Customer profile not found.');
      }
      final counts = await _dashboard.customerCounts(customerId);
      final orders = await _orders.listOrders(
        customerId: customerId,
        limit: 8,
      );
      return _DashboardData(counts: counts, orders: orders);
    }

    final counts = await _dashboard.staffCounts();
    final orders = await _orders.listOrders(limit: 8);
    final lowStock = await _inventory.listLowStock();
    return _DashboardData(
      counts: counts,
      orders: orders,
      lowStock: lowStock,
    );
  }

  void _refresh() {
    setState(() => _future = _load());
  }

  @override
  Widget build(BuildContext context) {
    final user = context.read<AuthProvider>().user!;
    return FutureBuilder<_DashboardData>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const LoadingView(message: 'Loading your dashboard…');
        }
        if (snapshot.hasError) {
          return ErrorView(
            message: 'Could not load the dashboard.\n${snapshot.error}',
            onRetry: _refresh,
          );
        }
        final data = snapshot.data!;
        return SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              PageHeader(
                title: 'Good day, ${user.fullName.split(' ').first}',
                subtitle: user.isCustomer
                    ? 'Here is a snapshot of your furniture orders.'
                    : 'Here is what is happening in the workshop today.',
                actions: [
                  OutlinedButton.icon(
                    onPressed: _refresh,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Refresh'),
                  ),
                ],
              ),
              Wrap(
                spacing: 14,
                runSpacing: 14,
                children: user.isCustomer
                    ? _customerStats(data.counts)
                    : _staffStats(data.counts),
              ),
              const SizedBox(height: 24),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 3,
                    child: _RecentOrders(
                      orders: data.orders,
                      isCustomer: user.isCustomer,
                      onChanged: _refresh,
                    ),
                  ),
                  if (!user.isCustomer) ...[
                    const SizedBox(width: 16),
                    Expanded(
                      flex: 2,
                      child: _LowStockPanel(
                        materials: data.lowStock,
                        onStockUp: _refresh,
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  List<Widget> _staffStats(Map<String, int> counts) {
    return [
      StatCard(
        icon: Icons.receipt_long_outlined,
        label: 'Orders awaiting review',
        value: '${counts['pending_orders'] ?? 0}',
        color: AppColors.warning,
      ),
      StatCard(
        icon: Icons.handyman_outlined,
        label: 'In production',
        value: '${counts['in_production'] ?? 0}',
        color: AppColors.brown,
      ),
      StatCard(
        icon: Icons.check_circle_outline,
        label: 'Ready for pickup',
        value: '${counts['ready'] ?? 0}',
        color: AppColors.success,
      ),
      StatCard(
        icon: Icons.groups_outlined,
        label: 'Registered customers',
        value: '${counts['customers'] ?? 0}',
        color: AppColors.blue,
      ),
      StatCard(
        icon: Icons.inventory_2_outlined,
        label: 'Low-stock materials',
        value: '${counts['low_stock'] ?? 0}',
        color: AppColors.danger,
      ),
      StatCard(
        icon: Icons.chair_outlined,
        label: 'Active products',
        value: '${counts['products'] ?? 0}',
        color: AppColors.info,
      ),
    ];
  }

  List<Widget> _customerStats(Map<String, int> counts) {
    return [
      StatCard(
        icon: Icons.receipt_long_outlined,
        label: 'My orders',
        value: '${counts['my_orders'] ?? 0}',
        color: AppColors.blue,
      ),
      StatCard(
        icon: Icons.pending_actions_outlined,
        label: 'Awaiting review',
        value: '${counts['pending_orders'] ?? 0}',
        color: AppColors.warning,
      ),
      StatCard(
        icon: Icons.handyman_outlined,
        label: 'In production',
        value: '${counts['in_production'] ?? 0}',
        color: AppColors.brown,
      ),
      StatCard(
        icon: Icons.check_circle_outline,
        label: 'Completed',
        value: '${counts['completed'] ?? 0}',
        color: AppColors.success,
      ),
    ];
  }
}

class _DashboardData {
  const _DashboardData({
    required this.counts,
    required this.orders,
    this.lowStock = const [],
  });

  final Map<String, int> counts;
  final List<Order> orders;
  final List<WoodMaterial> lowStock;
}

class _RecentOrders extends StatelessWidget {
  const _RecentOrders({
    required this.orders,
    required this.isCustomer,
    required this.onChanged,
  });

  final List<Order> orders;
  final bool isCustomer;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Text(
                'Recent orders',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textDark,
                ),
              ),
              const Spacer(),
              if (orders.isNotEmpty)
                Text(
                  '${orders.length} shown',
                  style: const TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 12,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (orders.isEmpty)
            const EmptyView(
              icon: Icons.receipt_long_outlined,
              title: 'No orders yet',
              message: 'Orders will appear here as soon as they are placed.',
            )
          else
            ...orders.map(
              (order) => _OrderRow(order: order, onChanged: onChanged),
            ),
        ],
      ),
    );
  }
}

class _OrderRow extends StatelessWidget {
  const _OrderRow({required this.order, required this.onChanged});

  final Order order;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () async {
        await Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => OrderDetailPage(orderId: order.id),
          ),
        );
        onChanged();
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        child: Row(
          children: [
            Expanded(
              flex: 4,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    order.orderNo,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      color: AppColors.textDark,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    order.customerName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 12.5,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              flex: 3,
              child: Text(
                Fmt.date(order.orderDate),
                style: const TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 12.5,
                ),
              ),
            ),
            Expanded(
              flex: 3,
              child: Text(
                Fmt.peso(order.totalAmount),
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  color: AppColors.textDark,
                ),
              ),
            ),
            OrderStatusChip(status: order.status),
          ],
        ),
      ),
    );
  }
}

class _LowStockPanel extends StatelessWidget {
  const _LowStockPanel({required this.materials, required this.onStockUp});

  final List<WoodMaterial> materials;
  final VoidCallback onStockUp;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Low stock alert',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.textDark,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Materials at or below their reorder level.',
            style: TextStyle(color: AppColors.textMuted, fontSize: 12.5),
          ),
          const SizedBox(height: 14),
          if (materials.isEmpty)
            const EmptyView(
              icon: Icons.check_circle_outline,
              title: 'Everything is stocked',
              message: 'No materials need reordering right now.',
            )
          else
            ...materials.map(
              (material) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: AppColors.danger.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(
                        Icons.warning_amber_outlined,
                        color: AppColors.danger,
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            material.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                              color: AppColors.textDark,
                            ),
                          ),
                          Text(
                            '${Fmt.number(material.quantity)} ${material.unit} left'
                            ' · reorder at ${Fmt.number(material.reorderLevel)}',
                            style: const TextStyle(
                              color: AppColors.textMuted,
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
