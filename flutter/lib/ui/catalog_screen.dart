import 'package:flutter/material.dart';

import '../app.dart';
import '../data/catalog.dart';
import 'product_screen.dart';
import 'strings.dart';
import 'widgets.dart';

class CatalogScreen extends StatelessWidget {
  const CatalogScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final products = AppScope.of(context).catalog.products;
    return Scaffold(
      appBar: AppBar(title: const Text(S.tabCatalog)),
      body: CustomScrollView(
        slivers: [
          const SliverPadding(
            padding: EdgeInsets.fromLTRB(16, 4, 16, 12),
            sliver: SliverToBoxAdapter(
              child: Text(S.catalogHint, style: TextStyle(fontSize: 16)),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            sliver: SliverGrid(
              gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                maxCrossAxisExtent: 260,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 0.78,
              ),
              delegate: SliverChildBuilderDelegate(
                (context, i) => _ProductTile(products[i]),
                childCount: products.length,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProductTile extends StatelessWidget {
  const _ProductTile(this.product);
  final Product product;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final energy = product.nutrient(NutrientKey.energy);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: Key('product-${product.slug}'),
        onTap: () => Navigator.of(context).push(ProductScreen.route(product)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: ProductPicture(product)),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${product.category.icon} ${product.category.name.kk}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${fmtNutrient(energy)} / ${fmtAmount(product.basis.amount)} ${S.unit(product.basis.unit)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
