import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/formatters.dart';
import '../../core/widgets/app_widgets.dart';
import '../../models/inventory.dart';
import '../../repositories/inventory_repository.dart';
import '../orders/new_order_page.dart';

class CatalogPage extends StatefulWidget {
  const CatalogPage({super.key});

  @override
  State<CatalogPage> createState() => _CatalogPageState();
}

class _CatalogPageState extends State<CatalogPage> {
  final _repository = InventoryRepository();
  late Future<List<Product>> _future;

  @override
  void initState() {
    super.initState();
    _future = _repository.listProducts(activeOnly: true);
  }

  void _reload() {
    setState(() => _future = _repository.listProducts(activeOnly: true));
  }

  Future<void> _order(Product product) async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => NewOrderPage(product: product)),
    );
    if (created == true) _reload();
  }

  Future<void> _customOrder() async {
    final created = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => const NewOrderPage()),
    );
    if (created == true) _reload();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PageHeader(
            title: 'Product catalog',
            subtitle:
                'Ready-made pieces you can order today, or request a custom build.',
            actions: [
              FilledButton.icon(
                onPressed: _customOrder,
                icon: const Icon(Icons.design_services_outlined),
                label: const Text('Custom order'),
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
                  return const LoadingView(message: 'Loading the catalog…');
                }
                if (snapshot.hasError) {
                  return ErrorView(
                    message: 'Could not load the catalog.\n${snapshot.error}',
                    onRetry: _reload,
                  );
                }
                final products = snapshot.data ?? const <Product>[];
                if (products.isEmpty) {
                  return AppCard(
                    child: EmptyView(
                      icon: Icons.chair_outlined,
                      title: 'No products available yet',
                      message:
                          'Ready-made pieces will show up here once the '
                          'workshop adds them.',
                      action: FilledButton.icon(
                        onPressed: _customOrder,
                        icon: const Icon(Icons.design_services_outlined),
                        label: const Text('Request a custom piece'),
                      ),
                    ),
                  );
                }
                return SingleChildScrollView(
                  child: Wrap(
                    spacing: 16,
                    runSpacing: 16,
                    children: [
                      for (final product in products)
                        _ProductCard(
                          product: product,
                          onOrder: () => _order(product),
                        ),
                    ],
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

class _ProductCard extends StatelessWidget {
  const _ProductCard({required this.product, required this.onOrder});

  final Product product;
  final VoidCallback onOrder;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 300,
      child: AppCard(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppColors.brown.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.chair_outlined,
                    color: AppColors.brown,
                  ),
                ),
                const Spacer(),
                if (product.category != null)
                  StatusPill(
                    label: product.category!,
                    color: AppColors.info,
                  ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              product.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.textDark,
              ),
            ),
            const SizedBox(height: 6),
            SizedBox(
              height: 36,
              child: Text(
                product.description?.isNotEmpty == true
                    ? product.description!
                    : 'Handcrafted by the workshop.',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.textMuted,
                  fontSize: 12.5,
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Text(
                  Fmt.peso(product.price),
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                    color: AppColors.blue,
                  ),
                ),
                const Spacer(),
                Text(
                  product.inStock
                      ? '${product.stockQuantity} in stock'
                      : 'Out of stock',
                  style: TextStyle(
                    color: product.inStock
                        ? AppColors.success
                        : AppColors.danger,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: product.inStock ? onOrder : null,
                icon: const Icon(Icons.add_shopping_cart),
                label: const Text('Order this item'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
