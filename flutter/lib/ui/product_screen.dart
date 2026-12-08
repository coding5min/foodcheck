import 'package:flutter/material.dart';

import '../app.dart';
import '../data/catalog.dart';
import '../data/product_images.dart';
import 'strings.dart';
import 'widgets.dart';

class ProductScreen extends StatelessWidget {
  const ProductScreen({super.key, required this.product});
  final Product product;

  static Route<void> route(Product p) => MaterialPageRoute(
    settings: RouteSettings(name: '/products/${p.slug}'),
    builder: (_) => ProductScreen(product: p),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final p = product;
    final img = productImages[p.category.slug];
    return Scaffold(
      appBar: AppBar(title: Text('${p.category.icon} ${p.category.name.kk}')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(20),
                      child: SizedBox(height: 220, child: ProductPicture(p)),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      p.name.kk,
                      style: theme.textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (p.brand != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        '${S.brand}: ${p.brand}',
                        style: theme.textTheme.bodyLarge,
                      ),
                    ],
                    const SizedBox(height: 12),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Chip(
                        avatar: const Icon(Icons.scale, size: 18),
                        label: Text(
                          S.per(p.basis),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    LayoutBuilder(
                      builder: (context, c) {
                        final columns = c.maxWidth < 300 ? 1 : 2;
                        final w = (c.maxWidth - 12 * (columns - 1)) / columns;
                        return Wrap(
                          spacing: 12,
                          runSpacing: 12,
                          children: [
                            for (final k in NutrientKey.values)
                              SizedBox(
                                width: w,
                                child: _NutrientTile(k, p.nutrient(k)),
                              ),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 20),
                    FilledButton.icon(
                      key: const Key('compare-this'),
                      onPressed: () =>
                          AppScope.of(context).controller.compareWith(p.slug),
                      icon: const Icon(Icons.bar_chart),
                      label: const Text(S.compareThis),
                    ),
                    const SizedBox(height: 20),
                    _SourceCard(p.source, img),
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

class _NutrientTile extends StatelessWidget {
  const _NutrientTile(this.k, this.n);
  final NutrientKey k;
  final Nutrient n;

  @override
  Widget build(BuildContext context) {
    final color = nutrientColor(k);
    final note = nutrientNote(n);
    return Container(
      key: Key('nutrient-${k.name}'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: color.withValues(alpha: 0.4), width: 1.5),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${nutrientEmoji(k)} ${S.nutrient(k)}',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              fmtNutrient(n),
              style: TextStyle(
                fontSize: 30,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ),
          if (note != null) ...[
            const SizedBox(height: 4),
            Text(note, style: const TextStyle(fontSize: 13)),
          ],
        ],
      ),
    );
  }
}

class _SourceCard extends StatelessWidget {
  const _SourceCard(this.s, this.img);
  final Source s;
  final ProductImage? img;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget row(String label, String value) => Padding(
      padding: const EdgeInsets.only(top: 8),
      child: SelectableText.rich(
        TextSpan(
          children: [
            TextSpan(
              text: '$label: ',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            TextSpan(text: value),
          ],
        ),
        style: theme.textTheme.bodyMedium,
      ),
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '📚 ${S.source}',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            row(
              S.source,
              '${s.isLabel ? S.sourceLabel : S.sourceDatabase} — ${s.name}',
            ),
            row(s.isLabel ? S.sample : S.record, s.record),
            row(S.link, s.url),
            row(S.retrieved, s.retrievedAt),
            const SizedBox(height: 8),
            Text(s.note.kk, style: theme.textTheme.bodyMedium),
            if (img != null) ...[
              const Divider(height: 24),
              Text(
                '${S.photo}: ${img!.credit}, ${img!.license}',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
