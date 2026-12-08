// Build-time settings. Override with --dart-define, for example:
//   flutter run --dart-define=SCANNER_THRESHOLD=0.8
//   flutter run --dart-define=SCANNER_MODEL_DIR=assets/model_tm/

abstract final class AppConfig {
  /// Asset folder with model.json, weights.bin and metadata.json
  /// (a Teachable Machine "TensorFlow.js" export). Must end with '/'.
  static const modelDir = String.fromEnvironment(
    'SCANNER_MODEL_DIR',
    defaultValue: 'assets/model/',
  );

  /// Below this confidence the scanner says it is not sure.
  static final confidenceThreshold = double.parse(
    const String.fromEnvironment('SCANNER_THRESHOLD', defaultValue: '0.7'),
  );

  /// Explicit model label → catalog product slug. Labels are compared after
  /// trim + lower-case. A label missing here gives an "unknown" result.
  static const labelToSlug = <String, String>{
    'chips': 'lays-chips-nature',
    'chocolate': 'milka-alpine-milk',
    'soda': 'cola-regular-usda',
    'apple': 'apple-raw-usda',
    'banana': 'banana-raw-usda',
    'yogurt': 'yogurt-plain-whole-milk-usda',
  };
}
