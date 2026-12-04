import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_widgets.dart';
import '../../models/order.dart';
import '../../repositories/order_repository.dart';
import '../../state/auth_provider.dart';
import 'new_order_page.dart';
import 'order_detail_page.dart';

class OrdersPage extends StatefulWidget {
  const OrdersPage({super.key});

  @override
  State<OrdersPage> createState() => _OrdersPageState();
}

class _OrdersPageState extends State<OrdersPage> {
  final _repository = OrderRepository();
  OrderStatus? _status;
  late Future<List<Order>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<List<Order>> _load() async {
    final user = context.read<AuthProvider>().user!;
    int? customerId;
    if (user.isCustomer) {
      customerId = await _repository.customerIdForUser(user.userId);
      if (customerId == null) {
        throw Exception('Customer profile not found.');
      }
    }
    return _repository.listOrders(customerId: customerId, status: _status);
  }

  void _reload() {
    setState(() => _future = _load());
  }

  Future<void> _openDetail(Order order) async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => OrderDetailPage(orderId: order.id)),
    );
    _reload();
  }

  Future<void> _createOrder() async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const NewOrderPage()),
    );
    if (created == true) _reload();
  }

  @override
  Widget build(BuildContext context) {
    final user = context.read<AuthProvider>().user!;
    return Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PageHeader(
            title: user.isCustomer ? 'My orders' : 'Orders',
            subtitle: user.isCustomer
                ? 'Follow every custom and ready-made order you have placed.'
                : 'Review requests, approve pricing and move orders through the workshop.',
            actions: [
              if (user.isCustomer)
                FilledButton.icon(
                  onPressed: _createOrder,
                  icon: const Icon(Icons.add),
                  label: const Text('New order'),
                ),
              OutlinedButton.icon(
                onPressed: _reload,
                icon: const Icon(Icons.refresh),
                label: const Text('Refresh'),
              ),
            ],
          ),
          SizedBox(
            width: 240,
            child: DropdownButtonFormField<OrderStatus?>(
              initialValue: _status,
              decoration: const InputDecoration(
                labelText: 'Filter by status',
                prefixIcon: Icon(Icons.filter_list),
              ),
              items: [
                const DropdownMenuItem<OrderStatus?>(
                  value: null,
                  child: Text('All statuses'),
                ),
                for (final status in OrderStatus.values)
                  DropdownMenuItem<OrderStatus?>(
                    value: status,
                    child: Text(status.label),
                  ),
              ],
              onChanged: (value) {
                setState(() {
                  _status = value;
                  _future = _load();
                });
              },
            ),
          ),
          const SizedBox(height: 18),
          Expanded(
            child: FutureBuilder<List<Order>>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting &&
                    !snapshot.hasData) {
                  return const LoadingView(message: 'Loading orders…');
                }
                if (snapshot.hasError) {
                  return ErrorView(
                    message: 'Could not load orders.\n${snapshot.error}',
                    onRetry: _reload,
                  );
                }
                final orders = snapshot.data ?? const <Order>[];
                if (orders.isEmpty) {
                  return AppCard(
                    child: EmptyView(
                      icon: Icons.receipt_long_outlined,
                      title: 'No orders found',
                      message: _status == null
                          ? 'Orders will appear here once they are placed.'
                          : 'There are no ${_status!.label.toLowerCase()} orders.',
                      action: user.isCustomer
                          ? FilledButton.icon(
                              onPressed: _createOrder,
                              icon: const Icon(Icons.add),
                              label: const Text('Create an order'),
                            )
                          : null,
                    ),
                  );
                }
                return AppCard(
                  padding: EdgeInsets.zero,
                  child: TableSurface(
                    child: DataTable(
                            columnSpacing: 28,
                            horizontalMargin: 20,
                            headingRowColor: WidgetStatePropertyAll(
                              AppColors.cream.withValues(alpha: 0.6),
                            ),
                            columns: const [
                              DataColumn(label: Text('Order #')),
                              DataColumn(label: Text('Customer')),
                              DataColumn(label: Text('Date')),
                              DataColumn(label: Text('Items')),
                              DataColumn(label: Text('Total')),
                              DataColumn(label: Text('Status')),
                              DataColumn(label: Text('')),
                            ],
                            rows: [
                              for (final order in orders)
                                DataRow(
                                  onSelectChanged: (_) => _openDetail(order),
                                  cells: [
                                    DataCell(
                                      Text(
                                        order.orderNo,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.blue,
                                        ),
                                      ),
                                    ),
                                    DataCell(Text(order.customerName)),
                                    DataCell(
                                      Text(Fmt.date(order.orderDate)),
                                    ),
                                    DataCell(Text('${order.itemCount}')),
                                    DataCell(
                                      Text(
                                        Fmt.peso(order.totalAmount),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    DataCell(
                                      OrderStatusChip(status: order.status),
                                    ),
                                    const DataCell(
                                      Icon(
                                        Icons.chevron_right,
                                        color: AppColors.textMuted,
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
