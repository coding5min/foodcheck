import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:foodcheck_ai/config.dart';
import 'package:foodcheck_ai/data/catalog.dart';
import 'package:foodcheck_ai/data/compare.dart';
import 'package:foodcheck_ai/data/product_images.dart';
import 'package:foodcheck_ai/scanner/classifier.dart';
import 'package:foodcheck_ai/scanner/picker.dart';
import 'package:foodcheck_ai/ui/strings.dart';

Catalog loadCatalog() =>
    Catalog.fromJsonString(File('assets/data/catalog.json').readAsStringSync());

void main() {
  final catalog = loadCatalog();

  group('catalog', () {
    test('six categories, one sample each, all per 100 g with every value', () {
      expect(catalog.products, hasLength(6));
      expect(catalog.products.map((p) => p.category.slug).toSet(), {
        'chips',
        'chocolate',
        'soda',
        'apple',
        'banana',
        'yogurt',
      });
      for (final p in catalog.products) {
        expect(p.basis, const Basis(amount: 100, unit: 'g'), reason: p.slug);
        for (final k in NutrientKey.values) {
          expect(p.nutrient(k).value, isNotNull, reason: '${p.slug} ${k.name}');
        }
        expect(p.nutrient(NutrientKey.energy).unit, 'kcal');
        expect(p.source.url, startsWith('https://'));
        expect(
          File(productImages[p.category.slug]!.asset).existsSync(),
          isTrue,
        );
      }
    });

    test('values match the source snapshots', () {
      final chips = catalog.bySlug('lays-chips-nature')!;
      expect(chips.source.isLabel, isTrue);
      expect(chips.nutrient(NutrientKey.salt).value, 0.65);
      final cola = catalog.bySlug('cola-regular-usda')!;
      expect(cola.nutrient(NutrientKey.sugar).value, 9.94);
      expect(cola.nutrient(NutrientKey.energy).value, 42);
      // USDA gives sodium 3 mg → salt 3 × 2.5 / 1000 g.
      final salt = cola.nutrient(NutrientKey.salt);
      expect(salt.method, NutrientMethod.sodiumTimes2_5);
      expect(salt.value, closeTo(salt.sodiumMg! * 2.5 / 1000, 1e-9));
    });

    test('every catalog slug is reachable from a model label', () {
      expect(
        AppConfig.labelToSlug.values.toSet(),
        catalog.products.map((p) => p.slug).toSet(),
      );
    });

    test('parses the web API response including a 100 ml product', () {
      const body = '''
{"products":[{"slug":"coca-cola-original","category":{"slug":"soda","name":{"kk":"Газдалған сусын","ru":"Газированный напиток"},"icon":"🥤"},
"name":{"kk":"Coca-Cola","ru":"Coca-Cola"},"brand":"Coca-Cola","basis":{"amount":100,"unit":"ml"},
"nutrients":{"sugar":{"value":10.6,"unit":"g","method":"source"},"salt":{"value":null,"unit":"g"},
"fat":{"value":0,"unit":"g","method":"source"},"energy":{"value":42,"unit":"kcal","method":"source"}},
"source":{"kind":"label","name":"Open Food Facts","record":"r","url":"https://x","labelImageUrl":null,
"note":{"kk":"k","ru":"r"},"retrievedAt":"2026-12-08"}}]}''';
      final c = Catalog.fromJsonString(body);
      final p = c.products.single;
      expect(p.basis.unit, 'ml');
      expect(p.nutrient(NutrientKey.salt).value, isNull);
      expect(fmtNutrient(p.nutrient(NutrientKey.salt)), S.noData);
    });
  });

  group('compare', () {
    test('same basis: difference and bars on the row scale', () {
      final rows = compareProducts(
        catalog.bySlug('milka-alpine-milk')!,
        catalog.bySlug('apple-raw-usda')!,
      );
      final sugar = rows.firstWhere((r) => r.key == NutrientKey.sugar);
      expect(sugar.status, RowStatus.ok);
      expect(sugar.diff, 44.61);
      expect(sugar.barA, 1);
      expect(sugar.barB, closeTo(10.39 / 55, 1e-9));
    });

    test('different basis or missing value: no difference', () {
      final a = catalog.bySlug('apple-raw-usda')!;
      final ml = Product(
        slug: 'drink',
        category: a.category,
        name: a.name,
        brand: null,
        basis: const Basis(amount: 100, unit: 'ml'),
        nutrients: a.nutrients,
        source: a.source,
      );
      expect(
        compareRow(NutrientKey.sugar, a, ml).status,
        RowStatus.basisDiffers,
      );
      final missing = Product(
        slug: 'm',
        category: a.category,
        name: a.name,
        brand: null,
        basis: a.basis,
        nutrients: {
          ...a.nutrients,
          NutrientKey.fat: const Nutrient(value: null, unit: 'g'),
        },
        source: a.source,
      );
      final r = compareRow(NutrientKey.fat, a, missing);
      expect(r.status, RowStatus.missing);
      expect(r.diff, isNull);
    });
  });

  group('scan outcome', () {
    test('confident mapped label → recognized product', () {
      final o = interpret(
        [const LabelScore('Apple ', 0.9), const LabelScore('banana', 0.1)],
        catalog,
        threshold: 0.7,
      );
      expect(o.kind, ScanKind.recognized);
      expect(o.product!.slug, 'apple-raw-usda');
    });

    test('below threshold → unsure', () {
      final o = interpret(
        [const LabelScore('chocolate', 0.69), const LabelScore('chips', 0.3)],
        catalog,
        threshold: 0.7,
      );
      expect(o.kind, ScanKind.unsure);
    });

    test('label outside the catalog → unknown, even when confident', () {
      final o = interpret(
        [const LabelScore('Background', 0.99)],
        catalog,
        threshold: 0.7,
      );
      expect(o.kind, ScanKind.unknown);
      expect(o.product, isNull);
    });
  });

  group('picker errors', () {
    test('platform codes map to messages', () {
      expect(
        mapPickError('camera_access_denied', PhotoSource.camera).kind,
        PickFailureKind.cameraDenied,
      );
      expect(
        mapPickError('photo_access_denied', PhotoSource.gallery).kind,
        PickFailureKind.galleryDenied,
      );
      expect(
        mapPickError('no_available_camera', PhotoSource.camera).kind,
        PickFailureKind.noCamera,
      );
      expect(
        mapPickError(
          'error',
          PhotoSource.camera,
          'Permission denial: CAMERA',
        ).kind,
        PickFailureKind.cameraDenied,
      );
      expect(
        mapPickError('io', PhotoSource.gallery, 'disk').kind,
        PickFailureKind.other,
      );
    });
  });

  test('Kazakh number format', () {
    expect(fmt(0.0025), '0,0025');
    expect(fmt(0.115), '0,115');
    expect(fmt(0.65), '0,65');
    expect(fmt(10.39), '10,39');
    expect(fmt(513), '513');
    expect(fmt(0), '0');
  });
}
