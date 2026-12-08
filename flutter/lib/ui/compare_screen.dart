import 'package:flutter/material.dart';

import '../app.dart';
import '../data/catalog.dart';
import '../data/compare.dart';
import 'strings.dart';
import 'widgets.dart';

String shortName(Product p) => '${p.category.icon} ${p.category.name.kk}';

class CompareScreen extends StatelessWidget {
  const CompareScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final scope = AppScope.of(context);
    final ctl = scope.controller;
    final catalog = scope.catalog;
    final a = ctl.compareA == null ? null : catalog.bySlug(ctl.compareA!);
    final b = ctl.compareB == null ? null : catalog.bySlug(ctl.compareB!);

    final Widget body;
    if (a == null || b == null) {
      body = const InfoBox(text: S.comparePickBoth);
    } else if (a.slug == b.slug) {
      body = InfoBox(
        text: S.compareSame,
        icon: Icons.warning_amber,
        color: Theme.of(context).colorScheme.error,
      );
    } else {
      final rows = compareProducts(a, b);
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (a.basis == b.basis)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                S.compareBarsNote(a.basis),
                style: const TextStyle(fontSize: 15),
              ),
            ),
          for (final r in rows)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _RowCard(row: r, a: a, b: b),
            ),
        ],
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text(S.compareTitle)),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Picker(
                    key: const Key('compare-a'),
                    label: S.compareFirst,
                    value: a?.slug,
                    products: catalog.products,
                    onChanged: (s) => ctl.setCompare(a: s),
                  ),
                  const SizedBox(height: 8),
                  Center(
                    child: IconButton.filledTonal(
                      tooltip: S.compareSwap,
                      onPressed: a == null && b == null
                          ? null
                          : ctl.swapCompare,
                      icon: const Icon(Icons.swap_vert),
                    ),
                  ),
                  const SizedBox(height: 8),
                  _Picker(
                    key: const Key('compare-b'),
                    label: S.compareSecond,
                    value: b?.slug,
                    products: catalog.products,
                    onChanged: (s) => ctl.setCompare(b: s),
                  ),
                  const SizedBox(height: 20),
                  body,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Picker extends StatelessWidget {
  const _Picker({
    super.key,
    required this.label,
    required this.value,
    required this.products,
    required this.onChanged,
  });
  final String label;
  final String? value;
  final List<Product> products;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return DropdownButtonFormField<String>(
      // Rebuild when the controller changes the value (e.g. from a card).
      key: ValueKey('$label-$value'),
      initialValue: value,
      isExpanded: true,
      itemHeight: 56,
      decoration: InputDecoration(
        labelText: label,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
        filled: true,
        fillColor: Colors.white,
      ),
      hint: const Text(S.comparePick),
      style: const TextStyle(fontSize: 18, color: Colors.black87),
      items: [
        for (final p in products)
          DropdownMenuItem(
            value: p.slug,
            child: Text(shortName(p), overflow: TextOverflow.ellipsis),
          ),
      ],
      onChanged: (s) {
        if (s != null) onChanged(s);
      },
    );
  }
}

class _RowCard extends StatelessWidget {
  const _RowCard({required this.row, required this.a, required this.b});
  final CompareRow row;
  final Product a;
  final Product b;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = nutrientColor(row.key);
    final unit = S.unit(row.a.unit);
    final String summary;
    switch (row.status) {
      case RowStatus.basisDiffers:
        summary = S.compareBasisDiffers;
      case RowStatus.missing:
        summary = S.compareMissing;
      case RowStatus.ok:
        final d = row.diff!;
        summary = d == 0
            ? S.equal
            : S.moreIn(
                shortName(d > 0 ? a : b),
                S.nutrient(row.key).toLowerCase(),
                '${fmt(d.abs())} $unit',
              );
    }
    return Card(
      key: Key('row-${row.key.name}'),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${nutrientEmoji(row.key)} ${S.nutrient(row.key)}, $unit',
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 10),
            _Bar(product: a, n: row.a, fraction: row.barA, color: color),
            const SizedBox(height: 10),
            _Bar(
              product: b,
              n: row.b,
              fraction: row.barB,
              color: color.withValues(alpha: 0.55),
            ),
            const SizedBox(height: 10),
            Text(
              summary,
              style: theme.textTheme.bodyLarge?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({
    required this.product,
    required this.n,
    required this.fraction,
    required this.color,
  });
  final Product product;
  final Nutrient n;
  final double? fraction;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final value = fmtNutrient(n);
    return Semantics(
      label: '${shortName(product)}: $value',
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  shortName(product),
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 15),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Container(
              height: 18,
              color: const Color(0xFFE7ECE6),
              alignment: Alignment.centerLeft,
              child: fraction == null
                  ? null
                  : FractionallySizedBox(
                      // A tiny but non-zero value still gets a visible sliver.
                      widthFactor: fraction! == 0
                          ? 0
                          : fraction!.clamp(0.015, 1.0),
                      child: Container(color: color),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
