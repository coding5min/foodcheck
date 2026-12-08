// The pure-Dart interpreter must give the same probabilities as TensorFlow.js
// for the bundled model. Fixtures: tool/make_model_fixtures.mjs (tfjs-node).

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:foodcheck_ai/scanner/classifier.dart';
import 'package:foodcheck_ai/scanner/preprocess.dart';
import 'package:foodcheck_ai/scanner/tfjs_layers_model.dart';

void main() {
  late TfjsLayersModel model;
  late List<String> labels;

  setUpAll(() {
    model = TfjsLayersModel.parse(
      File('assets/model/model.json').readAsStringSync(),
      File('assets/model/weights.bin').readAsBytesSync(),
    );
    labels =
        (jsonDecode(
                  File('assets/model/metadata.json').readAsStringSync(),
                )['labels']
                as List)
            .cast<String>();
  });

  test('model input is 224×224 with six labels', () {
    expect(model.inputSize, 224);
    expect(labels, ['chips', 'chocolate', 'soda', 'apple', 'banana', 'yogurt']);
  });

  final expected =
      (jsonDecode(
                File('test/fixtures/expected.json').readAsStringSync(),
              )['expected']
              as List)
          .cast<Map<String, dynamic>>();

  for (final e in expected) {
    test('matches tfjs-node on ${e['file']}', () {
      final bytes = File('test/fixtures/${e['file']}').readAsBytesSync();
      final probs = model.predict(
        imageToInput(decodeImage(bytes), model.inputSize),
      );
      final want = (e['probabilities'] as Map<String, dynamic>)
          .cast<String, num>();
      for (var i = 0; i < labels.length; i++) {
        expect(
          probs[i],
          closeTo(want[labels[i]]!.toDouble(), 1e-4),
          reason: labels[i],
        );
      }
      final sum = probs.fold<double>(0, (a, b) => a + b);
      expect(sum, closeTo(1, 1e-4));
    });
  }

  test('rejects files that are not images', () {
    expect(
      () => decodeImage(Uint8List.fromList(utf8.encode('not an image'))),
      throwsA(isA<UnsupportedImageException>()),
    );
    expect(
      () => decodeImage(
        Uint8List.fromList(
          File('test/fixtures/apple.png').readAsBytesSync().sublist(0, 100),
        ),
      ),
      throwsA(isA<UnsupportedImageException>()),
    );
  });

  test('rejects a model.json with unsupported layers', () {
    final bad = jsonEncode({
      'format': 'layers-model',
      'modelTopology': {
        'class_name': 'Sequential',
        'config': {
          'layers': [
            {
              'class_name': 'LSTM',
              'config': {'name': 'lstm'},
            },
          ],
        },
      },
      'weightsManifest': [],
    });
    expect(
      () => TfjsLayersModel.parse(bad, Uint8List(0)),
      throwsA(isA<ModelFormatException>()),
    );
  });

  test('rejects truncated weights', () {
    expect(
      () => TfjsLayersModel.parse(
        File('assets/model/model.json').readAsStringSync(),
        Uint8List(1000),
      ),
      throwsA(isA<ModelFormatException>()),
    );
  });

  test('ranks labels by probability', () {
    final r = rank(['a', 'b', 'c'], [0.2, 0.7, 0.1]);
    expect(r.map((e) => e.label), ['b', 'a', 'c']);
  });
}
