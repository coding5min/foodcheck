// Photo → ranked model labels, and the scan outcome shown to the child.

import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:flutter/services.dart' show AssetBundle, rootBundle;

import '../config.dart';
import '../data/catalog.dart';
import 'preprocess.dart';
import 'tfjs_layers_model.dart';

class LabelScore {
  const LabelScore(this.label, this.score);
  final String label;
  final double score;
}

class ModelLoadException implements Exception {
  ModelLoadException(this.cause);
  final Object cause;
  @override
  String toString() => 'ModelLoadException: $cause';
}

/// Anything that turns photo bytes into ranked labels. The app uses
/// [TfjsFoodClassifier]; widget tests pass a fake.
abstract class FoodClassifier {
  /// Labels the model knows, in output order.
  List<String> get labels;

  /// Throws [UnsupportedImageException] for unreadable files.
  Future<List<LabelScore>> classify(Uint8List imageBytes);
}

class TfjsFoodClassifier implements FoodClassifier {
  TfjsFoodClassifier._(this._model, this.labels, this.isPrototype);

  final TfjsLayersModel _model;
  @override
  final List<String> labels;

  /// True for the script-trained prototype shipped with the project.
  final bool isPrototype;

  /// Loads model.json, its weight shards and metadata.json from [dir]
  /// (an asset folder ending with '/').
  static Future<TfjsFoodClassifier> load({
    String dir = AppConfig.modelDir,
    AssetBundle? bundle,
  }) async {
    final b = bundle ?? rootBundle;
    try {
      final modelJson = await b.loadString('${dir}model.json');
      final meta =
          jsonDecode(await b.loadString('${dir}metadata.json'))
              as Map<String, dynamic>;
      final labels = (meta['labels'] as List).cast<String>();
      final paths = <String>[
        for (final g in (jsonDecode(modelJson)['weightsManifest'] as List))
          for (final p in (g as Map<String, dynamic>)['paths'] as List)
            p as String,
      ];
      final builder = BytesBuilder(copy: false);
      for (final p in paths) {
        final data = await b.load('$dir$p');
        builder.add(
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        );
      }
      final weights = builder.takeBytes();
      final model = await Isolate.run(
        () => TfjsLayersModel.parse(modelJson, weights),
      );
      final probe = await Isolate.run(
        () => model.predict(Tensor(model.inputSize, model.inputSize, 3)),
      );
      if (probe.length != labels.length) {
        throw ModelFormatException(
          'model has ${probe.length} outputs, metadata.json has ${labels.length} labels',
        );
      }
      final user = meta['userMetadata'];
      final prototype = user is Map && user['foodcheckPrototype'] == true;
      return TfjsFoodClassifier._(model, List.unmodifiable(labels), prototype);
    } catch (e) {
      throw ModelLoadException(e);
    }
  }

  @override
  Future<List<LabelScore>> classify(Uint8List imageBytes) {
    final model = _model;
    final labels = this.labels;
    // Decoding and inference take ~0.5–2 s, so keep them off the UI thread.
    return Isolate.run(() => classifySync(model, labels, imageBytes));
  }

  static List<LabelScore> classifySync(
    TfjsLayersModel model,
    List<String> labels,
    Uint8List bytes,
  ) {
    final input = imageToInput(decodeImage(bytes), model.inputSize);
    final probs = model.predict(input);
    return rank(labels, probs);
  }
}

List<LabelScore> rank(List<String> labels, List<double> probs) {
  final out = [
    for (var i = 0; i < labels.length; i++) LabelScore(labels[i], probs[i]),
  ];
  out.sort((a, b) => b.score.compareTo(a.score));
  return out;
}

String normalizeLabel(String label) => label.trim().toLowerCase();

enum ScanKind {
  /// Confident and the label maps to a catalog product.
  recognized,

  /// Best guess is below the confidence threshold.
  unsure,

  /// The label is not one of the catalog categories (e.g. a "background"
  /// class in a custom Teachable Machine model).
  unknown,
}

class ScanOutcome {
  const ScanOutcome(this.kind, this.top, this.product, this.ranked);

  final ScanKind kind;
  final LabelScore top;

  /// Catalog product for the top label, when the label is mapped.
  final Product? product;
  final List<LabelScore> ranked;
}

ScanOutcome interpret(
  List<LabelScore> ranked,
  Catalog catalog, {
  double? threshold,
  Map<String, String> labelToSlug = AppConfig.labelToSlug,
}) {
  final limit = threshold ?? AppConfig.confidenceThreshold;
  final top = ranked.first;
  final slug = labelToSlug[normalizeLabel(top.label)];
  final product = slug == null ? null : catalog.bySlug(slug);
  if (product == null) return ScanOutcome(ScanKind.unknown, top, null, ranked);
  if (top.score < limit) {
    return ScanOutcome(ScanKind.unsure, top, product, ranked);
  }
  return ScanOutcome(ScanKind.recognized, top, product, ranked);
}
