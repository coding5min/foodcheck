// Side-by-side comparison of two catalog products (same rules as the web
// frontend's src/lib/compare.ts).

import 'catalog.dart';

enum RowStatus { ok, basisDiffers, missing }

class CompareRow {
  const CompareRow({
    required this.key,
    required this.a,
    required this.b,
    required this.status,
    this.diff,
    this.barA,
    this.barB,
  });

  final NutrientKey key;
  final Nutrient a;
  final Nutrient b;
  final RowStatus status;

  /// a − b, only when [status] is [RowStatus.ok].
  final double? diff;

  /// Bar lengths 0–1 on this row's own scale (larger value = 1).
  final double? barA;
  final double? barB;
}

/// Removes float noise such as 55 − 0.5 = 54.49999…
double round4(double n) => (n * 10000).roundToDouble() / 10000;

CompareRow compareRow(NutrientKey key, Product a, Product b) {
  final na = a.nutrient(key);
  final nb = b.nutrient(key);
  if (a.basis != b.basis) {
    return CompareRow(key: key, a: na, b: nb, status: RowStatus.basisDiffers);
  }
  final va = na.value;
  final vb = nb.value;
  if (va == null || vb == null) {
    return CompareRow(key: key, a: na, b: nb, status: RowStatus.missing);
  }
  final max = va > vb ? va : vb;
  return CompareRow(
    key: key,
    a: na,
    b: nb,
    status: RowStatus.ok,
    diff: round4(va - vb),
    barA: max > 0 ? va / max : 0,
    barB: max > 0 ? vb / max : 0,
  );
}

List<CompareRow> compareProducts(Product a, Product b) => [
  for (final k in NutrientKey.values) compareRow(k, a, b),
];
