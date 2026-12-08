// Catalog data model. The JSON shape is the FoodCheck web API contract
// (GET /api/v1/products, backend/internal/catalog/model.go), so the bundled
// offline file assets/data/catalog.json can be refreshed from the API.

import 'dart:convert';

import 'package:flutter/services.dart' show AssetBundle, rootBundle;

class Localized {
  const Localized({required this.kk, required this.ru});

  final String kk;
  final String ru;

  factory Localized.fromJson(Map<String, dynamic> j) =>
      Localized(kk: j['kk'] as String, ru: j['ru'] as String);
}

class Category {
  const Category({required this.slug, required this.name, required this.icon});

  final String slug;
  final Localized name;
  final String icon;

  factory Category.fromJson(Map<String, dynamic> j) => Category(
    slug: j['slug'] as String,
    name: Localized.fromJson(j['name'] as Map<String, dynamic>),
    icon: j['icon'] as String,
  );
}

class Basis {
  const Basis({required this.amount, required this.unit});

  final double amount;

  /// "g" or "ml".
  final String unit;

  factory Basis.fromJson(Map<String, dynamic> j) =>
      Basis(amount: (j['amount'] as num).toDouble(), unit: j['unit'] as String);

  @override
  bool operator ==(Object other) =>
      other is Basis && other.amount == amount && other.unit == unit;

  @override
  int get hashCode => Object.hash(amount, unit);
}

enum NutrientKey { sugar, salt, fat, energy }

/// How a value was obtained.
enum NutrientMethod {
  /// As given by the source.
  source,

  /// Salt computed from sodium: salt (g) = sodium (mg) × 2.5 / 1000.
  sodiumTimes2_5,
}

class Nutrient {
  const Nutrient({
    required this.value,
    required this.unit,
    this.method,
    this.sodiumMg,
  });

  /// Null when the source has no value.
  final double? value;
  final String unit;
  final NutrientMethod? method;
  final double? sodiumMg;

  factory Nutrient.fromJson(Map<String, dynamic> j) {
    final m = j['method'] as String?;
    return Nutrient(
      value: (j['value'] as num?)?.toDouble(),
      unit: j['unit'] as String,
      method: switch (m) {
        'source' => NutrientMethod.source,
        'sodium_x2.5' => NutrientMethod.sodiumTimes2_5,
        null || '' => null,
        _ => throw FormatException('unknown nutrient method: $m'),
      },
      sodiumMg: (j['sodiumMg'] as num?)?.toDouble(),
    );
  }
}

class Source {
  const Source({
    required this.kind,
    required this.name,
    required this.record,
    required this.url,
    required this.labelImageUrl,
    required this.note,
    required this.retrievedAt,
  });

  /// "label" (values from the package label) or "database".
  final String kind;
  final String name;
  final String record;
  final String url;
  final String? labelImageUrl;
  final Localized note;
  final String retrievedAt;

  bool get isLabel => kind == 'label';

  factory Source.fromJson(Map<String, dynamic> j) => Source(
    kind: j['kind'] as String,
    name: j['name'] as String,
    record: j['record'] as String,
    url: j['url'] as String,
    labelImageUrl: j['labelImageUrl'] as String?,
    note: Localized.fromJson(j['note'] as Map<String, dynamic>),
    retrievedAt: j['retrievedAt'] as String,
  );
}

class Product {
  const Product({
    required this.slug,
    required this.category,
    required this.name,
    required this.brand,
    required this.basis,
    required this.nutrients,
    required this.source,
  });

  final String slug;
  final Category category;
  final Localized name;
  final String? brand;
  final Basis basis;
  final Map<NutrientKey, Nutrient> nutrients;
  final Source source;

  Nutrient nutrient(NutrientKey k) => nutrients[k]!;

  factory Product.fromJson(Map<String, dynamic> j) {
    final n = j['nutrients'] as Map<String, dynamic>;
    return Product(
      slug: j['slug'] as String,
      category: Category.fromJson(j['category'] as Map<String, dynamic>),
      name: Localized.fromJson(j['name'] as Map<String, dynamic>),
      brand: j['brand'] as String?,
      basis: Basis.fromJson(j['basis'] as Map<String, dynamic>),
      nutrients: {
        for (final k in NutrientKey.values)
          k: Nutrient.fromJson(n[k.name] as Map<String, dynamic>),
      },
      source: Source.fromJson(j['source'] as Map<String, dynamic>),
    );
  }
}

class Catalog {
  Catalog(List<Product> products)
    : products = List.unmodifiable(products),
      _bySlug = {for (final p in products) p.slug: p};

  final List<Product> products;
  final Map<String, Product> _bySlug;

  Product? bySlug(String slug) => _bySlug[slug];

  Product? byCategory(String categorySlug) {
    for (final p in products) {
      if (p.category.slug == categorySlug) return p;
    }
    return null;
  }

  /// Parses the API response body `{"products": [...]}`.
  factory Catalog.fromJsonString(String body) {
    final j = jsonDecode(body) as Map<String, dynamic>;
    final list = (j['products'] as List)
        .map((e) => Product.fromJson(e as Map<String, dynamic>))
        .toList();
    return Catalog(list);
  }

  static const assetPath = 'assets/data/catalog.json';

  static Future<Catalog> load([AssetBundle? bundle]) async =>
      Catalog.fromJsonString(
        await (bundle ?? rootBundle).loadString(assetPath),
      );
}
