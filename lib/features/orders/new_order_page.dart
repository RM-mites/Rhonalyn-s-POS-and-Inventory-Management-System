import 'package:flutter/material.dart';
import 'package:postgres/postgres.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_widgets.dart';
import '../../models/inventory.dart';
import '../../models/order.dart';
import '../../repositories/order_repository.dart';
import '../../state/auth_provider.dart';

class NewOrderPage extends StatefulWidget {
  const NewOrderPage({super.key, this.product});

  final Product? product;

  @override
  State<NewOrderPage> createState() => _NewOrderPageState();
}

class _NewOrderPageState extends State<NewOrderPage> {
  final _formKey = GlobalKey<FormState>();
  final _notes = TextEditingController();
  final _repository = OrderRepository();
  final List<_DraftItem> _items = [];
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    final product = widget.product;
    _items.add(
      _DraftItem(
        name: product?.name ?? '',
        productId: product?.id,
        unitPrice: product?.price ?? 0,
      ),
    );
  }

  @override
  void dispose() {
    for (final item in _items) {
      item.dispose();
    }
    _notes.dispose();
    super.dispose();
  }

  void _addItem() {
    setState(() => _items.add(_DraftItem()));
  }

  void _removeItem(int index) {
    if (_items.length == 1) {
      showSnack(
        context,
        'An order needs at least one item.',
        error: true,
      );
      return;
    }
    setState(() {
      _items.removeAt(index).dispose();
    });
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    FocusScope.of(context).unfocus();

    final user = context.read<AuthProvider>().user!;
    setState(() => _submitting = true);
    try {
      final customerId = await _repository.customerIdForUser(user.userId);
      if (customerId == null) {
        throw Exception('Customer profile not found.');
      }

      final items = <NewOrderItem>[];
      for (final draft in _items) {
        final quantity = int.tryParse(draft.quantity.text.trim()) ?? 0;
        items.add(
          NewOrderItem(
            name: draft.name.text.trim(),
            productId: draft.productId,
            quantity: quantity,
            unitPrice: draft.unitPrice,
            specifications: _parseSpecifications(draft.specs.text),
            specialInstructions: draft.instructions.text.trim().isEmpty
                ? null
                : draft.instructions.text.trim(),
          ),
        );
      }

      await _repository.createOrder(
        customerId: customerId,
        notes: _notes.text.trim().isEmpty ? null : _notes.text.trim(),
        items: items,
      );

      if (!mounted) return;
      showSnack(context, 'Order submitted. We will review the pricing soon.');
      Navigator.of(context).pop(true);
    } on PgException catch (error) {
      if (mounted) showSnack(context, error.message, error: true);
    } catch (error) {
      if (mounted) showSnack(context, 'Could not place order. $error', error: true);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  static Map<String, String> _parseSpecifications(String text) {
    final specs = <String, String>{};
    for (final line in text.split('\n')) {
      final trimmed = line.trim();
      if (trimmed.isEmpty) continue;
      final separator = trimmed.indexOf(':');
      if (separator == -1) {
        specs['Detail ${specs.length + 1}'] = trimmed;
      } else {
        final key = trimmed.substring(0, separator).trim();
        final value = trimmed.substring(separator + 1).trim();
        if (key.isNotEmpty && value.isNotEmpty) {
          specs[key] = value;
        }
      }
    }
    return specs;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.cream,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        title: const Text('New order'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(28),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 860),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const PageHeader(
                    title: 'Request a piece',
                    subtitle:
                        'Describe what you need. The workshop will review the '
                        'details and confirm the final price.',
                  ),
                  for (var i = 0; i < _items.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 16),
                      child: _ItemEditor(
                        index: i,
                        draft: _items[i],
                        canRemove: _items.length > 1,
                        onRemove: () => _removeItem(i),
                      ),
                    ),
                  OutlinedButton.icon(
                    onPressed: _submitting ? null : _addItem,
                    icon: const Icon(Icons.add),
                    label: const Text('Add another item'),
                  ),
                  const SizedBox(height: 20),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Order notes',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: AppColors.textDark,
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextFormField(
                          controller: _notes,
                          maxLines: 3,
                          decoration: const InputDecoration(
                            hintText:
                                'Delivery preferences, target date or other '
                                'details for the whole order.',
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: _submitting
                            ? null
                            : () => Navigator.of(context).pop(),
                        child: const Text('Cancel'),
                      ),
                      const SizedBox(width: 10),
                      FilledButton.icon(
                        onPressed: _submitting ? null : _submit,
                        icon: _submitting
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.send_outlined),
                        label: const Text('Submit order'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DraftItem {
  _DraftItem({
    String name = '',
    this.productId,
    this.unitPrice = 0,
  }) : name = TextEditingController(text: name),
       quantity = TextEditingController(text: '1'),
       specs = TextEditingController(),
       instructions = TextEditingController();

  final TextEditingController name;
  final int? productId;
  final double unitPrice;
  final TextEditingController quantity;
  final TextEditingController specs;
  final TextEditingController instructions;

  void dispose() {
    name.dispose();
    quantity.dispose();
    specs.dispose();
    instructions.dispose();
  }
}

class _ItemEditor extends StatelessWidget {
  const _ItemEditor({
    required this.index,
    required this.draft,
    required this.canRemove,
    required this.onRemove,
  });

  final int index;
  final _DraftItem draft;
  final bool canRemove;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Item ${index + 1}',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppColors.textDark,
                ),
              ),
              const Spacer(),
              if (canRemove)
                IconButton(
                  onPressed: onRemove,
                  icon: const Icon(Icons.delete_outline),
                  color: AppColors.danger,
                  tooltip: 'Remove item',
                ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                flex: 3,
                child: TextFormField(
                  controller: draft.name,
                  decoration: const InputDecoration(
                    labelText: 'Item description',
                    hintText: 'e.g. Custom narra dining table',
                  ),
                  validator: (value) =>
                      (value == null || value.trim().isEmpty)
                      ? 'Describe the item'
                      : null,
                ),
              ),
              const SizedBox(width: 14),
              SizedBox(
                width: 130,
                child: TextFormField(
                  controller: draft.quantity,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(labelText: 'Quantity'),
                  validator: (value) {
                    final parsed = int.tryParse(value?.trim() ?? '');
                    if (parsed == null || parsed <= 0) {
                      return 'Invalid';
                    }
                    return null;
                  },
                ),
              ),
              if (draft.productId != null) ...[
                const SizedBox(width: 14),
                SizedBox(
                  width: 160,
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Catalog price',
                    ),
                    child: Text(Fmt.peso(draft.unitPrice)),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: draft.specs,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Specifications (optional)',
              hintText:
                  'One per line, e.g.\nMaterial: Narra\nSize: 6-seater\nFinish: Glossy',
            ),
          ),
          const SizedBox(height: 14),
          TextFormField(
            controller: draft.instructions,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'Special instructions (optional)',
            ),
          ),
        ],
      ),
    );
  }
}
