import 'package:flutter/material.dart';
import 'package:postgres/postgres.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_widgets.dart';
import '../../models/order.dart';
import '../../models/user.dart';
import '../../repositories/order_repository.dart';
import '../../state/auth_provider.dart';

class OrderDetailPage extends StatefulWidget {
  const OrderDetailPage({super.key, required this.orderId});

  final int orderId;

  @override
  State<OrderDetailPage> createState() => _OrderDetailPageState();
}

class _OrderDetailPageState extends State<OrderDetailPage> {
  final _repository = OrderRepository();
  late Future<_DetailData> _future;
  bool _working = false;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_DetailData> _load() async {
    final order = await _repository.fetchOrder(widget.orderId);
    if (order == null) {
      throw Exception('This order no longer exists.');
    }
    final items = await _repository.listItems(widget.orderId);
    return _DetailData(order: order, items: items);
  }

  void _reload() {
    setState(() => _future = _load());
  }

  Future<void> _applyStatus(OrderStatus status, {String? notes}) async {
    setState(() => _working = true);
    try {
      await _repository.updateStatus(
        orderId: widget.orderId,
        status: status,
        reviewerId: context.read<AuthProvider>().user!.userId,
        reviewNotes: notes,
      );
      if (!mounted) return;
      showSnack(context, 'Order marked ${status.label.toLowerCase()}.');
      _reload();
    } on PgException catch (error) {
      if (mounted) showSnack(context, error.message, error: true);
    } catch (error) {
      if (mounted) showSnack(context, 'Update failed. $error', error: true);
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _cancelOrder() async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Cancel this order?',
      message:
          'The customer will see this order as cancelled. This cannot be '
          'undone from the app.',
      confirmLabel: 'Cancel order',
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    await _applyStatus(OrderStatus.cancelled);
  }

  Future<void> _reviewAndApprove(_DetailData data) async {
    final result = await showDialog<_ReviewResult>(
      context: context,
      builder: (_) => _ReviewDialog(items: data.items),
    );
    if (result == null || !mounted) return;

    final reviewerId = context.read<AuthProvider>().user!.userId;
    setState(() => _working = true);
    try {
      await _repository.saveItemPricing(widget.orderId, result.prices);
      await _repository.updateStatus(
        orderId: widget.orderId,
        status: OrderStatus.approved,
        reviewerId: reviewerId,
        reviewNotes: result.notes,
      );
      if (!mounted) return;
      showSnack(context, 'Order approved and pricing saved.');
      _reload();
    } on PgException catch (error) {
      if (mounted) showSnack(context, error.message, error: true);
    } catch (error) {
      if (mounted) showSnack(context, 'Approval failed. $error', error: true);
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _checkout(_DetailData data) async {
    final result = await showDialog<_CheckoutResult>(
      context: context,
      builder: (_) =>
          _CheckoutDialog(total: data.order.totalAmount),
    );
    if (result == null || !mounted) return;

    final cashierId = context.read<AuthProvider>().user!.userId;
    setState(() => _working = true);
    try {
      await _repository.completeSale(
        orderId: widget.orderId,
        cashierId: cashierId,
        paymentMethod: result.method,
        amountTendered: result.tendered,
        discount: result.discount,
      );
      if (!mounted) return;
      showSnack(context, 'Sale completed successfully.');
      _reload();
    } on PgException catch (error) {
      if (mounted) showSnack(context, error.message, error: true);
    } catch (error) {
      if (mounted) showSnack(context, 'Checkout failed. $error', error: true);
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = context.read<AuthProvider>().user!;
    return Scaffold(
      backgroundColor: AppColors.cream,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        title: const Text('Order details'),
      ),
      body: FutureBuilder<_DetailData>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return const LoadingView(message: 'Loading order…');
          }
          if (snapshot.hasError) {
            return ErrorView(
              message: 'Could not load this order.\n${snapshot.error}',
              onRetry: _reload,
            );
          }
          final data = snapshot.data!;
          final order = data.order;
          return SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                PageHeader(
                  title: order.orderNo,
                  subtitle: 'Placed ${Fmt.dateTime(order.orderDate)}',
                  actions: [OrderStatusChip(status: order.status)],
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 3,
                      child: Column(
                        children: [
                          _ItemsCard(data: data),
                          const SizedBox(height: 16),
                          _NotesCard(order: order),
                        ],
                      ),
                    ),
                    const SizedBox(width: 16),
                    SizedBox(
                      width: 320,
                      child: Column(
                        children: [
                          _CustomerCard(order: order),
                          const SizedBox(height: 16),
                          _ActionsCard(
                            order: order,
                            user: user,
                            working: _working,
                            onReview: () => _reviewAndApprove(data),
                            onCancel: _cancelOrder,
                            onStartProduction: () =>
                                _applyStatus(OrderStatus.inProduction),
                            onReady: () => _applyStatus(OrderStatus.ready),
                            onCheckout: () => _checkout(data),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _DetailData {
  const _DetailData({required this.order, required this.items});

  final Order order;
  final List<OrderItem> items;
}

class _ItemsCard extends StatelessWidget {
  const _ItemsCard({required this.data});

  final _DetailData data;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Requested items',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.textDark,
            ),
          ),
          const SizedBox(height: 12),
          const _ItemsHeader(),
          const Divider(height: 18),
          for (final item in data.items) _ItemRow(item: item),
          const Divider(height: 18),
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              'Order total: ${Fmt.peso(data.order.totalAmount)}',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.textDark,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ItemsHeader extends StatelessWidget {
  const _ItemsHeader();

  @override
  Widget build(BuildContext context) {
    const style = TextStyle(
      color: AppColors.textMuted,
      fontSize: 11.5,
      fontWeight: FontWeight.w600,
    );
    return const Row(
      children: [
        Expanded(flex: 5, child: Text('ITEM', style: style)),
        Expanded(
          flex: 1,
          child: Text('QTY', style: style, textAlign: TextAlign.right),
        ),
        Expanded(
          flex: 2,
          child: Text('UNIT', style: style, textAlign: TextAlign.right),
        ),
        Expanded(
          flex: 2,
          child: Text('PRICE', style: style, textAlign: TextAlign.right),
        ),
        Expanded(
          flex: 2,
          child: Text('TOTAL', style: style, textAlign: TextAlign.right),
        ),
      ],
    );
  }
}

class _ItemRow extends StatelessWidget {
  const _ItemRow({required this.item});

  final OrderItem item;

  @override
  Widget build(BuildContext context) {
    final specs = item.specifications.entries
        .where((entry) => entry.value != null && '${entry.value}'.isNotEmpty)
        .map((entry) => '${_pretty(entry.key)}: ${entry.value}')
        .join(' · ');

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 5,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.itemName,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    color: AppColors.textDark,
                  ),
                ),
                if (specs.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      specs,
                      style: const TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 12,
                      ),
                    ),
                  ),
                if (item.specialInstructions != null &&
                    item.specialInstructions!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      'Note: ${item.specialInstructions}',
                      style: const TextStyle(
                        color: AppColors.brown,
                        fontSize: 12,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            flex: 1,
            child: Text(
              '${item.quantity}',
              textAlign: TextAlign.right,
              style: const TextStyle(color: AppColors.textDark),
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              Fmt.peso(item.unitPrice),
              textAlign: TextAlign.right,
              style: const TextStyle(color: AppColors.textMuted),
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              item.estimatedPrice == null
                  ? '—'
                  : Fmt.peso(item.estimatedPrice),
              textAlign: TextAlign.right,
              style: TextStyle(
                color: item.estimatedPrice == null
                    ? AppColors.textMuted
                    : AppColors.textDark,
              ),
            ),
          ),
          Expanded(
            flex: 2,
            child: Text(
              Fmt.peso(item.lineTotal),
              textAlign: TextAlign.right,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                color: AppColors.textDark,
              ),
            ),
          ),
        ],
      ),
    );
  }

  static String _pretty(String key) {
    if (key.isEmpty) return key;
    final spaced = key.replaceAll('_', ' ');
    return spaced[0].toUpperCase() + spaced.substring(1);
  }
}

class _NotesCard extends StatelessWidget {
  const _NotesCard({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    if ((order.notes == null || order.notes!.isEmpty) &&
        (order.reviewNotes == null || order.reviewNotes!.isEmpty)) {
      return const SizedBox.shrink();
    }
    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (order.notes != null && order.notes!.isNotEmpty) ...[
            const Text(
              'Customer notes',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: AppColors.textDark,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              order.notes!,
              style: const TextStyle(color: AppColors.textMuted),
            ),
          ],
          if (order.reviewNotes != null &&
              order.reviewNotes!.isNotEmpty) ...[
            const SizedBox(height: 14),
            const Text(
              'Review notes',
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: AppColors.textDark,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              order.reviewNotes!,
              style: const TextStyle(color: AppColors.textMuted),
            ),
          ],
        ],
      ),
    );
  }
}

class _CustomerCard extends StatelessWidget {
  const _CustomerCard({required this.order});

  final Order order;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Order information',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.textDark,
            ),
          ),
          const SizedBox(height: 12),
          InfoRow(
            label: 'Customer',
            value: order.customerName,
            icon: Icons.person_outline,
          ),
          InfoRow(
            label: 'Placed on',
            value: Fmt.dateTime(order.orderDate),
            icon: Icons.schedule_outlined,
          ),
          InfoRow(
            label: 'Created by',
            value: order.createdByName ?? 'Customer (self-service)',
            icon: Icons.edit_outlined,
          ),
          if (order.reviewedAt != null)
            InfoRow(
              label: 'Reviewed on',
              value: Fmt.dateTime(order.reviewedAt),
              icon: Icons.verified_outlined,
            ),
          InfoRow(
            label: 'Items',
            value: '${order.itemCount}',
            icon: Icons.inventory_2_outlined,
          ),
          InfoRow(
            label: 'Total',
            value: Fmt.peso(order.totalAmount),
            icon: Icons.payments_outlined,
          ),
        ],
      ),
    );
  }
}

class _ActionsCard extends StatelessWidget {
  const _ActionsCard({
    required this.order,
    required this.user,
    required this.working,
    required this.onReview,
    required this.onCancel,
    required this.onStartProduction,
    required this.onReady,
    required this.onCheckout,
  });

  final Order order;
  final AppUser user;
  final bool working;
  final VoidCallback onReview;
  final VoidCallback onCancel;
  final VoidCallback onStartProduction;
  final VoidCallback onReady;
  final VoidCallback onCheckout;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Actions',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.textDark,
            ),
          ),
          const SizedBox(height: 12),
          if (!user.canApproveOrders)
            const Text(
              'Only the auditor / cashier or an administrator can move this '
              'order forward.',
              style: TextStyle(color: AppColors.textMuted, fontSize: 13),
            )
          else
            ..._buttonsForStatus(),
        ],
      ),
    );
  }

  List<Widget> _buttonsForStatus() {
    switch (order.status) {
      case OrderStatus.pending:
      case OrderStatus.underReview:
        return [
          FilledButton.icon(
            onPressed: working ? null : onReview,
            icon: const Icon(Icons.price_check),
            label: const Text('Review & approve'),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: working ? null : onCancel,
            style: OutlinedButton.styleFrom(foregroundColor: AppColors.danger),
            icon: const Icon(Icons.close),
            label: const Text('Cancel order'),
          ),
        ];
      case OrderStatus.approved:
        return [
          FilledButton.icon(
            onPressed: working ? null : onStartProduction,
            icon: const Icon(Icons.handyman_outlined),
            label: const Text('Start production'),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: working ? null : onCancel,
            style: OutlinedButton.styleFrom(foregroundColor: AppColors.danger),
            icon: const Icon(Icons.close),
            label: const Text('Cancel order'),
          ),
        ];
      case OrderStatus.inProduction:
        return [
          FilledButton.icon(
            onPressed: working ? null : onReady,
            icon: const Icon(Icons.check),
            label: const Text('Mark as ready'),
          ),
        ];
      case OrderStatus.ready:
        return [
          FilledButton.icon(
            onPressed: working ? null : onCheckout,
            icon: const Icon(Icons.point_of_sale),
            label: const Text('Complete sale'),
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: working ? null : onCancel,
            style: OutlinedButton.styleFrom(foregroundColor: AppColors.danger),
            icon: const Icon(Icons.close),
            label: const Text('Cancel order'),
          ),
        ];
      case OrderStatus.completed:
        return const [
          Text(
            'This order is complete. A sale record has been created.',
            style: TextStyle(color: AppColors.success, fontSize: 13),
          ),
        ];
      case OrderStatus.cancelled:
        return const [
          Text(
            'This order was cancelled. No further action is needed.',
            style: TextStyle(color: AppColors.textMuted, fontSize: 13),
          ),
        ];
    }
  }
}

class _ReviewResult {
  const _ReviewResult({required this.prices, this.notes});

  final Map<int, double> prices;
  final String? notes;
}

class _ReviewDialog extends StatefulWidget {
  const _ReviewDialog({required this.items});

  final List<OrderItem> items;

  @override
  State<_ReviewDialog> createState() => _ReviewDialogState();
}

class _ReviewDialogState extends State<_ReviewDialog> {
  late final Map<int, TextEditingController> _controllers;
  final _notes = TextEditingController();
  String? _error;

  @override
  void initState() {
    super.initState();
    _controllers = {
      for (final item in widget.items)
        item.id: TextEditingController(
          text: item.effectivePrice.toStringAsFixed(2),
        ),
    };
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    _notes.dispose();
    super.dispose();
  }

  void _submit() {
    final prices = <int, double>{};
    for (final entry in _controllers.entries) {
      final value = double.tryParse(entry.value.text.trim());
      if (value == null || value < 0) {
        setState(() => _error = 'Enter a valid price for every item.');
        return;
      }
      prices[entry.key] = value;
    }
    Navigator.of(
      context,
    ).pop(_ReviewResult(prices: prices, notes: _notes.text.trim()));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Review & approve order'),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Confirm or adjust the price quoted for each item.',
                style: TextStyle(color: AppColors.textMuted),
              ),
              const SizedBox(height: 16),
              for (final item in widget.items)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.itemName,
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                color: AppColors.textDark,
                              ),
                            ),
                            Text(
                              '${item.quantity} pc · base ${Fmt.peso(item.unitPrice)}',
                              style: const TextStyle(
                                color: AppColors.textMuted,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(
                        width: 150,
                        child: TextField(
                          controller: _controllers[item.id],
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: const InputDecoration(
                            labelText: 'Price',
                            prefixText: '₱ ',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              TextField(
                controller: _notes,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'Review notes (optional)',
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                Text(
                  _error!,
                  style: const TextStyle(color: AppColors.danger),
                ),
              ],
            ],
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
          child: const Text('Approve order'),
        ),
      ],
    );
  }
}

class _CheckoutResult {
  const _CheckoutResult({
    required this.method,
    required this.tendered,
    required this.discount,
  });

  final String method;
  final double tendered;
  final double discount;
}

class _CheckoutDialog extends StatefulWidget {
  const _CheckoutDialog({required this.total});

  final double total;

  @override
  State<_CheckoutDialog> createState() => _CheckoutDialogState();
}

class _CheckoutDialogState extends State<_CheckoutDialog> {
  late final TextEditingController _tendered;
  final _discount = TextEditingController(text: '0');
  String _method = 'cash';
  String? _error;

  static const _methods = {
    'cash': 'Cash',
    'gcash': 'GCash',
    'bank_transfer': 'Bank transfer',
    'card': 'Card',
  };

  @override
  void initState() {
    super.initState();
    _tendered = TextEditingController(
      text: widget.total.toStringAsFixed(2),
    );
  }

  @override
  void dispose() {
    _tendered.dispose();
    _discount.dispose();
    super.dispose();
  }

  void _submit() {
    final tendered = double.tryParse(_tendered.text.trim());
    final discount = double.tryParse(_discount.text.trim()) ?? 0;
    if (tendered == null) {
      setState(() => _error = 'Enter the amount tendered.');
      return;
    }
    if (tendered < widget.total - discount) {
      setState(
        () => _error = 'The amount tendered is less than the amount due.',
      );
      return;
    }
    Navigator.of(context).pop(
      _CheckoutResult(
        method: _method,
        tendered: tendered,
        discount: discount,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final due = (widget.total).toStringAsFixed(2);
    return AlertDialog(
      title: const Text('Complete sale'),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Amount due: ${Fmt.peso(widget.total)}',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.textDark,
              ),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              initialValue: _method,
              decoration: const InputDecoration(labelText: 'Payment method'),
              items: [
                for (final entry in _methods.entries)
                  DropdownMenuItem(value: entry.key, child: Text(entry.value)),
              ],
              onChanged: (value) {
                if (value != null) setState(() => _method = value);
              },
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _tendered,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Amount tendered',
                      prefixText: '₱ ',
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _discount,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Discount',
                      prefixText: '₱ ',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'Enter at least $due to complete this sale.',
              style: const TextStyle(
                color: AppColors.textMuted,
                fontSize: 12,
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(_error!, style: const TextStyle(color: AppColors.danger)),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _submit,
          child: const Text('Record payment'),
        ),
      ],
    );
  }
}
