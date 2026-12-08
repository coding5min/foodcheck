import 'package:flutter/material.dart';

import '../data/catalog.dart';
import '../data/product_images.dart';
import 'strings.dart';

/// Bundled product photo, or the category emoji if there is none.
class ProductPicture extends StatelessWidget {
  const ProductPicture(this.product, {super.key, this.fit = BoxFit.contain});
  final Product product;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final img = productImages[product.category.slug];
    final fallback = Center(
      child: Text(product.category.icon, style: const TextStyle(fontSize: 56)),
    );
    return ColoredBox(
      color: const Color(0xFFF1F4EF),
      child: img == null
          ? fallback
          : Image.asset(
              img.asset,
              fit: fit,
              semanticLabel: product.category.name.kk,
              errorBuilder: (_, _, _) => fallback,
            ),
    );
  }
}

/// Colour per nutrient, shared by the card and the comparison bars.
Color nutrientColor(NutrientKey k) => switch (k) {
  NutrientKey.sugar => const Color(0xFFD9467A),
  NutrientKey.salt => const Color(0xFF3B7DD8),
  NutrientKey.fat => const Color(0xFFE39B1B),
  NutrientKey.energy => const Color(0xFF2E9B5F),
};

String nutrientEmoji(NutrientKey k) => switch (k) {
  NutrientKey.sugar => '🍬',
  NutrientKey.salt => '🧂',
  NutrientKey.fat => '🧈',
  NutrientKey.energy => '⚡',
};

/// Small explanation under a value: how it was obtained.
String? nutrientNote(Nutrient n) =>
    n.method == NutrientMethod.sodiumTimes2_5 && n.sodiumMg != null
    ? S.saltFromSodium(n.sodiumMg!)
    : null;

class InfoBox extends StatelessWidget {
  const InfoBox({
    super.key,
    required this.text,
    this.icon = Icons.info_outline,
    this.color,
  });
  final String text;
  final IconData icon;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final c = color ?? scheme.primary;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: c),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: const TextStyle(fontSize: 15, height: 1.35),
            ),
          ),
        ],
      ),
    );
  }
}
