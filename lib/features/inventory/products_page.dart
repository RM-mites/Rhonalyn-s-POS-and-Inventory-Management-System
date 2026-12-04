import 'package:flutter/material.dart';
import 'package:postgres/postgres.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_widgets.dart';
import '../../models/inventory.dart';
import '../../repositories/inventory_repository.dart';

class ProductsPage extends StatefulWidget {
  const ProductsPage({super.key});

  @override
  State<ProductsPage> createState() => _ProductsPageState();
}

class _ProductsPageState extends State<ProductsPage> {
  final _repository = InventoryRepository();
  late Future<List<Product>> _future;

  @override
  void initState() {
    super.initState();
    _future = _repository.listProducts();
  }

  void _reload() {
    setState(() => _future = _repository.listProducts());
  }

  Future<void> _openEditor([Product? product]) async {
    final form = await showDialog<_ProductForm>(
      context: context,
      builder: (_) => _ProductDialog(product: product),
    );
    if (form == null) return;

    try {
      if (product == null) {
        await _repository.createProduct(
          name: form.name,
          description: form.description,
          category: form.category,
          price: form.price,
          stockQuantity: form.stockQuantity,
          isActive: form.isActive,
        );
      } else {
        await _repository.updateProduct(
          id: product.id,
          name: form.name,
          description: form.description,
          category: form.category,
          price: form.price,
          stockQuantity: form.stockQuantity,
          isActive: form.isActive,
        );
      }
      if (!mounted) return;
      showSnack(context, product == null ? 'Product added.' : 'Product updated.');
      _reload();
    } on PgException catch (error) {
      if (mounted) showSnack(context, error.message, error: true);
    } catch (error) {
      if (mounted) showSnack(context, 'Could not save product. $error', error: true);
    }
  }

  Future<void> _delete(Product product) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete ${product.name}?',
      message: 'This removes the product from the catalog.',
      confirmLabel: 'Delete',
      destructive: true,
    );
    if (!confirmed || !mounted) return;

    try {
      await _repository.deleteProduct(product.id);
      if (!mounted) return;
      showSnack(context, 'Product deleted.');
      _reload();
    } on PgException catch (error) {
      if (mounted) showSnack(context, error.message, error: true);
    } catch (error) {
      if (mounted) showSnack(context, 'Could not delete product. $error', error: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PageHeader(
            title: 'Products',
            subtitle: 'Manage the ready-made catalog and its stock levels.',
            actions: [
              FilledButton.icon(
                onPressed: () => _openEditor(),
                icon: const Icon(Icons.add),
                label: const Text('Add product'),
              ),
              OutlinedButton.icon(
                onPressed: _reload,
                icon: const Icon(Icons.refresh),
                label: const Text('Refresh'),
              ),
            ],
          ),
          Expanded(
            child: FutureBuilder<List<Product>>(
              future: _future,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting &&
                    !snapshot.hasData) {
                  return const LoadingView(message: 'Loading products…');
                }
                if (snapshot.hasError) {
                  return ErrorView(
                    message: 'Could not load products.\n${snapshot.error}',
                    onRetry: _reload,
                  );
                }
                final products = snapshot.data ?? const <Product>[];
                if (products.isEmpty) {
                  return AppCard(
                    child: EmptyView(
                      icon: Icons.chair_outlined,
                      title: 'No products yet',
                      message: 'Add ready-made pieces for customers to order.',
                      action: FilledButton.icon(
                        onPressed: () => _openEditor(),
                        icon: const Icon(Icons.add),
                        label: const Text('Add product'),
                      ),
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
                        DataColumn(label: Text('Product')),
                        DataColumn(label: Text('Category')),
                        DataColumn(label: Text('Price')),
                        DataColumn(label: Text('Stock')),
                        DataColumn(label: Text('Status')),
                        DataColumn(label: Text('')),
                      ],
                      rows: [
                        for (final product in products)
                          DataRow(
                            cells: [
                              DataCell(
                                Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      product.name,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.textDark,
                                      ),
                                    ),
                                    if (product.description != null &&
                                        product.description!.isNotEmpty)
                                      SizedBox(
                                        width: 280,
                                        child: Text(
                                          product.description!,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: AppColors.textMuted,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              DataCell(Text(product.category ?? '—')),
                              DataCell(
                                Text(
                                  Fmt.peso(product.price),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              DataCell(
                                Text(
                                  '${product.stockQuantity}',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: product.stockQuantity == 0
                                        ? AppColors.danger
                                        : AppColors.textDark,
                                  ),
                                ),
                              ),
                              DataCell(
                                StatusPill(
                                  label: product.isActive
                                      ? 'Active'
                                      : 'Inactive',
                                  color: product.isActive
                                      ? AppColors.success
                                      : AppColors.textMuted,
                                ),
                              ),
                              DataCell(
                                Row(
                                  children: [
                                    IconButton(
                                      onPressed: () => _openEditor(product),
                                      icon: const Icon(Icons.edit_outlined),
                                      tooltip: 'Edit',
                                      color: AppColors.blue,
                                    ),
                                    IconButton(
                                      onPressed: () => _delete(product),
                                      icon: const Icon(Icons.delete_outline),
                                      tooltip: 'Delete',
                                      color: AppColors.danger,
                                    ),
                                  ],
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

class _ProductForm {
  const _ProductForm({
    required this.name,
    required this.price,
    required this.stockQuantity,
    required this.isActive,
    this.description,
    this.category,
  });

  final String name;
  final String? description;
  final String? category;
  final double price;
  final int stockQuantity;
  final bool isActive;
}

class _ProductDialog extends StatefulWidget {
  const _ProductDialog({this.product});

  final Product? product;

  @override
  State<_ProductDialog> createState() => _ProductDialogState();
}

class _ProductDialogState extends State<_ProductDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _description;
  late final TextEditingController _category;
  late final TextEditingController _price;
  late final TextEditingController _stock;
  late bool _active;

  @override
  void initState() {
    super.initState();
    final product = widget.product;
    _name = TextEditingController(text: product?.name ?? '');
    _description = TextEditingController(text: product?.description ?? '');
    _category = TextEditingController(text: product?.category ?? '');
    _price = TextEditingController(
      text: product == null ? '0' : Fmt.number(product.price),
    );
    _stock = TextEditingController(
      text: product == null ? '0' : '${product.stockQuantity}',
    );
    _active = product?.isActive ?? true;
  }

  @override
  void dispose() {
    for (final controller in [_name, _description, _category, _price, _stock]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;
    Navigator.of(context).pop(
      _ProductForm(
        name: _name.text.trim(),
        description: _description.text,
        category: _category.text,
        price: double.parse(_price.text.trim()),
        stockQuantity: int.parse(_stock.text.trim()),
        isActive: _active,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.product != null;
    return AlertDialog(
      title: Text(editing ? 'Edit product' : 'Add product'),
      content: SizedBox(
        width: 500,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _name,
                  decoration: const InputDecoration(labelText: 'Name'),
                  validator: (value) =>
                      (value == null || value.trim().isEmpty)
                      ? 'Enter a name'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _description,
                  maxLines: 2,
                  decoration: const InputDecoration(
                    labelText: 'Description (optional)',
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _category,
                        decoration: const InputDecoration(
                          labelText: 'Category (optional)',
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _price,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Price',
                          prefixText: '₱ ',
                        ),
                        validator: (value) {
                          final parsed = double.tryParse(
                            value?.trim() ?? '',
                          );
                          if (parsed == null || parsed < 0) {
                            return 'Invalid price';
                          }
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _stock,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Stock',
                        ),
                        validator: (value) {
                          final parsed = int.tryParse(value?.trim() ?? '');
                          if (parsed == null || parsed < 0) {
                            return 'Invalid stock';
                          }
                          return null;
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Available in the catalog'),
                  value: _active,
                  onChanged: (value) => setState(() => _active = value),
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
          child: Text(editing ? 'Save changes' : 'Add product'),
        ),
      ],
    );
  }
}
