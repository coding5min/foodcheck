// Runs the whole Dart scanner pipeline (JPEG decode → EXIF orientation →
// centre crop → resize → model) on the 137 held-out photos from ml/data/test
// and compares with the tfjs-node evaluation in ml/evaluation.json.
//
// ml/data is not in git (see ml/README.md: `node collect.mjs`), so this test
// is skipped when the photos are missing.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:foodcheck_ai/scanner/classifier.dart';
import 'package:foodcheck_ai/scanner/tfjs_layers_model.dart';

void main() {
  final evalFile = File('../ml/evaluation.json');
  final dataDir = Directory('../ml/data/test');
  final available = evalFile.existsSync() && dataDir.existsSync();

  test(
    'held-out photos: Dart pipeline agrees with tfjs-node',
    () {
      final model = TfjsLayersModel.parse(
        File('assets/model/model.json').readAsStringSync(),
        File('assets/model/weights.bin').readAsBytesSync(),
      );
      final labels =
          (jsonDecode(
                    File('assets/model/metadata.json').readAsStringSync(),
                  )['labels']
                  as List)
              .cast<String>();
      final results =
          (jsonDecode(evalFile.readAsStringSync())['results'] as List)
              .cast<Map<String, dynamic>>();

      var sameLabel = 0, correct = 0, confident = 0, confidentCorrect = 0;
      var maxDiff = 0.0;
      final perClass = <String, List<int>>{};
      final disagreements = <String>[];
      final sw = Stopwatch()..start();
      for (final r in results) {
        final bytes = File('../ml/data/${r['file']}').readAsBytesSync();
        final ranked = TfjsFoodClassifier.classifySync(model, labels, bytes);
        final top = ranked.first;
        final truth = r['truth'] as String;
        perClass.putIfAbsent(truth, () => [0, 0]);
        perClass[truth]![1]++;
        if (top.label == r['predicted']) {
          sameLabel++;
        } else {
          disagreements.add(
            '${r['file']}: dart ${top.label} ${top.score.toStringAsFixed(3)}, '
            'tfjs ${r['predicted']} ${(r['confidence'] as num).toStringAsFixed(3)}',
          );
        }
        final diff = (top.score - (r['confidence'] as num)).abs();
        if (top.label == r['predicted'] && diff > maxDiff) maxDiff = diff;
        if (top.label == truth) {
          correct++;
          perClass[truth]![0]++;
        }
        if (top.score >= 0.7) {
          confident++;
          if (top.label == truth) confidentCorrect++;
        }
      }
      final n = results.length;
      final ms = sw.elapsedMilliseconds / n;
      // ignore: avoid_print
      print(
        '''
held-out photos: $n (${ms.toStringAsFixed(0)} ms per photo, JIT on this PC)
same top label as tfjs-node: $sameLabel/$n, max confidence difference ${maxDiff.toStringAsFixed(3)}
top-1 accuracy: $correct/$n = ${(100 * correct / n).toStringAsFixed(1)}%
confidence >= 0.7: $confident photos, correct $confidentCorrect (${(100 * confidentCorrect / confident).toStringAsFixed(1)}%)
per class: ${perClass.entries.map((e) => '${e.key} ${e.value[0]}/${e.value[1]}').join(', ')}
${disagreements.isEmpty ? 'no label disagreements' : 'disagreements:\n${disagreements.join('\n')}'}''',
      );
      // JPEG decoders differ slightly (libjpeg vs package:image), so allow a
      // few borderline photos to flip, but the bulk must agree.
      expect(sameLabel / n, greaterThanOrEqualTo(0.95));
    },
    skip: available ? false : 'ml/data/test is not downloaded',
    timeout: const Timeout(Duration(minutes: 10)),
  );
}
