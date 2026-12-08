// User flows: home → catalog, card → compare, scanner outcomes and errors.

import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foodcheck_ai/app.dart';
import 'package:foodcheck_ai/data/catalog.dart';
import 'package:foodcheck_ai/scanner/classifier.dart';
import 'package:foodcheck_ai/scanner/picker.dart';
import 'package:foodcheck_ai/scanner/preprocess.dart';
import 'package:foodcheck_ai/ui/strings.dart';

final photo = File('test/fixtures/apple.png').readAsBytesSync();

class FakeClassifier implements FoodClassifier {
  FakeClassifier(this.result);

  /// Either a ranked list or an exception to throw.
  final Object result;
  int calls = 0;

  @override
  List<String> get labels => const [
    'chips',
    'chocolate',
    'soda',
    'apple',
    'banana',
    'yogurt',
  ];

  @override
  Future<List<LabelScore>> classify(Uint8List imageBytes) async {
    calls++;
    final r = result;
    if (r is List<LabelScore>) return r;
    throw r;
  }
}

Future<void> pumpApp(
  WidgetTester tester, {
  FoodClassifier? classifier,
  Object? classifierError,
  PickImage? pick,
  Size size = const Size(390, 844),
}) async {
  tester.view.physicalSize = size * 3;
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  final catalog = Catalog.fromJsonString(
    File('assets/data/catalog.json').readAsStringSync(),
  );
  await tester.pumpWidget(
    FoodCheckApp(
      catalog: Future.value(catalog),
      loadClassifier: () => classifierError != null
          ? Future<FoodClassifier>.error(classifierError)
          : Future.value(classifier ?? FakeClassifier(const <LabelScore>[])),
      pickImage: pick ?? (_) async => photo,
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> openTab(WidgetTester tester, String label) async {
  await tester.tap(
    find.descendant(of: find.byType(NavigationBar), matching: find.text(label)),
  );
  await tester.pumpAndSettle();
}

Future<void> tapVisible(WidgetTester tester, Finder f) async {
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('home shows title and slogan; Бастау opens the catalog', (
    tester,
  ) async {
    await pumpApp(tester);
    expect(find.text(S.appName), findsOneWidget);
    expect(find.text(S.slogan), findsOneWidget);

    await tester.tap(find.byKey(const Key('start')));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(AppBar, S.tabCatalog), findsOneWidget);
    for (final slug in [
      'lays-chips-nature',
      'milka-alpine-milk',
      'cola-regular-usda',
      'apple-raw-usda',
      'banana-raw-usda',
      'yogurt-plain-whole-milk-usda',
    ]) {
      await tester.dragUntilVisible(
        find.byKey(Key('product-$slug')),
        find.byType(CustomScrollView),
        const Offset(0, -150),
      );
      expect(find.byKey(Key('product-$slug')), findsOneWidget);
    }
  });

  testWidgets(
    'product card shows values and source, and passes the product to compare',
    (tester) async {
      await pumpApp(tester);
      await tester.tap(find.byKey(const Key('start')));
      await tester.pumpAndSettle();
      await tapVisible(
        tester,
        find.byKey(const Key('product-milka-alpine-milk')),
      );

      expect(find.textContaining('Milka сүтті шоколады'), findsOneWidget);
      expect(find.text('100 г үшін'), findsOneWidget);
      expect(find.text('55 г'), findsOneWidget); // sugar
      expect(find.text('0,28 г'), findsOneWidget); // salt
      expect(find.text('31 г'), findsOneWidget); // fat
      expect(find.text('539 ккал'), findsOneWidget);
      await tester.ensureVisible(find.textContaining('3045140105502 —'));
      expect(
        find.textContaining(S.sourceLabel, findRichText: true),
        findsOneWidget,
      );

      await tapVisible(tester, find.byKey(const Key('compare-this')));

      expect(find.widgetWithText(AppBar, S.compareTitle), findsOneWidget);
      expect(
        find.text('🍫 Шоколад'),
        findsOneWidget,
      ); // first product preselected
      expect(find.text(S.comparePickBoth), findsOneWidget);

      await tester.tap(find.byKey(const Key('compare-b')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('🍎 Алма').last);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('row-sugar')), findsOneWidget);
      expect(find.text('🍫 Шоколад: қант 44,61 г көп'), findsOneWidget);
      await tester.ensureVisible(find.byKey(const Key('row-energy')));
      expect(
        find.text('🍫 Шоколад: калориялылығы 487 ккал көп'),
        findsOneWidget,
      );
    },
  );

  testWidgets('compare refuses the same product twice', (tester) async {
    await pumpApp(tester);
    await openTab(tester, S.tabCompare);
    await tester.tap(find.byKey(const Key('compare-a')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('🍌 Банан').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('compare-b')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('🍌 Банан').last);
    await tester.pumpAndSettle();
    expect(find.text(S.compareSame), findsOneWidget);
    expect(find.byKey(const Key('row-sugar')), findsNothing);
  });

  group('scanner', () {
    testWidgets('confident result opens the product card', (tester) async {
      await pumpApp(
        tester,
        classifier: FakeClassifier(const [
          LabelScore('apple', 0.93),
          LabelScore('banana', 0.05),
        ]),
      );
      await openTab(tester, S.tabScanner);
      expect(find.text(S.explanation), findsOneWidget);
      await tester.tap(find.byKey(const Key('gallery')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('preview')), findsOneWidget);
      expect(find.byKey(const Key('scan-result')), findsOneWidget);
      expect(find.text('🍎 Алма'), findsWidgets);
      expect(find.text(S.confidence(0.93)), findsOneWidget);

      await tapVisible(tester, find.byKey(const Key('open-card')));
      expect(find.textContaining('Алма, шикі'), findsOneWidget);
      expect(find.widgetWithText(NavigationBar, S.tabCatalog), findsOneWidget);
    });

    testWidgets('unknown label offers retake and manual choice', (
      tester,
    ) async {
      var picks = 0;
      await pumpApp(
        tester,
        classifier: FakeClassifier(const [
          LabelScore('Background', 0.97),
          LabelScore('apple', 0.03),
        ]),
        pick: (_) async {
          picks++;
          return photo;
        },
      );
      await openTab(tester, S.tabScanner);
      await tester.tap(find.byKey(const Key('camera')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('scan-unknown')), findsOneWidget);
      expect(find.byKey(const Key('open-card')), findsNothing);
      await tapVisible(tester, find.byKey(const Key('retake')));
      expect(picks, 2);

      await tapVisible(tester, find.byKey(const Key('choose-manually')));
      expect(find.widgetWithText(AppBar, S.tabCatalog), findsOneWidget);
    });

    testWidgets('low confidence says it is not sure', (tester) async {
      await pumpApp(
        tester,
        classifier: FakeClassifier(const [
          LabelScore('chocolate', 0.55),
          LabelScore('chips', 0.4),
        ]),
      );
      await openTab(tester, S.tabScanner);
      await tester.tap(find.byKey(const Key('gallery')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('scan-unsure')), findsOneWidget);
      expect(find.textContaining('🍫 Шоколад (55%)'), findsOneWidget);
      expect(find.byKey(const Key('choose-manually')), findsOneWidget);
    });

    testWidgets(
      'cancelled pick, denied camera and unreadable file show messages',
      (tester) async {
        Object? next;
        final classifier = FakeClassifier(const [LabelScore('apple', 0.9)]);
        await pumpApp(
          tester,
          classifier: classifier,
          pick: (_) async {
            final n = next;
            if (n is Exception) throw n;
            return n as Uint8List?;
          },
        );
        await openTab(tester, S.tabScanner);

        next = null;
        await tester.tap(find.byKey(const Key('gallery')));
        await tester.pumpAndSettle();
        expect(find.text(S.cancelled), findsOneWidget);
        expect(classifier.calls, 0);

        next = const PickFailure(PickFailureKind.cameraDenied);
        await tester.tap(find.byKey(const Key('camera')));
        await tester.pumpAndSettle();
        expect(find.text(S.cameraDenied), findsOneWidget);

        next = const PickFailure(PickFailureKind.noCamera);
        await tester.tap(find.byKey(const Key('camera')));
        await tester.pumpAndSettle();
        expect(find.text(S.noCamera), findsOneWidget);
      },
    );

    testWidgets('unsupported image', (tester) async {
      await pumpApp(
        tester,
        classifier: FakeClassifier(const UnsupportedImageException()),
      );
      await openTab(tester, S.tabScanner);
      await tester.tap(find.byKey(const Key('gallery')));
      await tester.pumpAndSettle();
      expect(find.text(S.unsupportedImage), findsOneWidget);
    });

    testWidgets('processing error', (tester) async {
      await pumpApp(tester, classifier: FakeClassifier(StateError('boom')));
      await openTab(tester, S.tabScanner);
      await tester.tap(find.byKey(const Key('gallery')));
      await tester.pumpAndSettle();
      expect(find.text(S.processingError), findsOneWidget);
    });

    testWidgets('model load failure keeps the app usable', (tester) async {
      await pumpApp(tester, classifierError: ModelLoadException('missing'));
      await openTab(tester, S.tabScanner);
      expect(find.text(S.modelError), findsOneWidget);
      expect(find.byKey(const Key('camera')), findsNothing);
      await openTab(tester, S.tabCatalog);
      expect(find.byKey(const Key('product-apple-raw-usda')), findsOneWidget);
    });

    testWidgets(
      'real bundled model: held-out banana photo is an unsure result',
      (tester) async {
        // The prototype mistakes this banana photo for chocolate at 69 %, below
        // the 0.7 threshold, so the app must not claim a result.
        final banana = File('test/fixtures/banana.png').readAsBytesSync();
        final classifier = await tester.runAsync(TfjsFoodClassifier.load);
        expect(classifier!.isPrototype, isTrue);
        await pumpApp(
          tester,
          classifier: classifier,
          pick: (_) async => banana,
        );
        await openTab(tester, S.tabScanner);
        expect(find.text(S.prototypeNote), findsOneWidget);
        await tester.tap(find.byKey(const Key('gallery')));
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(seconds: 3)),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('scan-unsure')), findsOneWidget);
        expect(find.textContaining('🍫 Шоколад (69%)'), findsOneWidget);
      },
    );
  });

  testWidgets('small screen (320×568): every tab renders without overflow', (
    tester,
  ) async {
    await pumpApp(
      tester,
      size: const Size(320, 568),
      classifier: FakeClassifier(const [
        LabelScore('chocolate', 0.55),
        LabelScore('chips', 0.4),
      ]),
    );
    await tapVisible(tester, find.byKey(const Key('start')));
    final yogurt = find.byKey(
      const Key('product-yogurt-plain-whole-milk-usda'),
    );
    await tester.dragUntilVisible(
      yogurt,
      find.byType(CustomScrollView),
      const Offset(0, -150),
    );
    await tester.pumpAndSettle();
    await tapVisible(tester, yogurt);
    expect(find.text('0,115 г'), findsOneWidget);
    expect(find.text(S.saltFromSodium(46)), findsOneWidget);
    await tapVisible(tester, find.byKey(const Key('compare-this')));
    await tester.tap(find.byKey(const Key('compare-b')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('🍟 Чипсы').last);
    await tester.pumpAndSettle();
    await openTab(tester, S.tabScanner);
    // The photo buttons must fit on the first screen without scrolling.
    await tester.tap(find.byKey(const Key('gallery')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('scan-unsure')), findsOneWidget);
    // The answer is scrolled into view under the preview.
    expect(find.byKey(const Key('scan-unsure')).hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
