// A small pure-Dart interpreter for TensorFlow.js "layers-model" files
// (model.json + weights.bin), enough to run a Teachable Machine image model:
// MobileNet (Conv2D, DepthwiseConv2D, BatchNormalization, ReLU, ZeroPadding2D,
// Add) + GlobalAveragePooling2D + Dense head.
//
// Why not TFLite: Teachable Machine's TF.js export is the format the project
// already uses on the web, and running it directly keeps one model file for
// both apps, works offline, needs no native plugin, and can be verified with
// `flutter test` against tfjs-node outputs (see test/model_test.dart).
//
// Tensors are float32, batch size 1, channels-last (HWC). Flat vectors are
// stored as 1×1×N.

import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

class Tensor {
  Tensor(this.h, this.w, this.c, [Float32List? data])
    : data = data ?? Float32List(h * w * c) {
    if (this.data.length != h * w * c) {
      throw ArgumentError('tensor data length ${this.data.length} != $h×$w×$c');
    }
  }

  final int h;
  final int w;
  final int c;
  final Float32List data;
}

class ModelFormatException implements Exception {
  ModelFormatException(this.message);
  final String message;
  @override
  String toString() => 'ModelFormatException: $message';
}

abstract class _Op {
  _Op(this.name);
  final String name;
  Tensor run(List<Tensor> inputs);
}

/// A loaded model. Immutable after construction, so it can be sent to an
/// isolate.
class TfjsLayersModel {
  TfjsLayersModel._(this._root, this.inputSize);

  final _Op _root;

  /// Expected input height/width (e.g. 224), from the InputLayer.
  final int inputSize;

  /// Parses `model.json` text and the concatenated weight shard bytes.
  factory TfjsLayersModel.parse(String modelJson, Uint8List weightBytes) {
    final Map<String, dynamic> j;
    try {
      j = jsonDecode(modelJson) as Map<String, dynamic>;
    } on FormatException catch (e) {
      throw ModelFormatException('model.json is not JSON: ${e.message}');
    }
    if (j['format'] != null && j['format'] != 'layers-model') {
      throw ModelFormatException('unsupported format ${j['format']}');
    }
    final weights = _readWeights(j['weightsManifest'], weightBytes);
    var topology = j['modelTopology'] as Map<String, dynamic>?;
    if (topology == null) throw ModelFormatException('no modelTopology');
    if (topology['model_config'] != null) {
      topology = topology['model_config'] as Map<String, dynamic>;
    }
    final b = _Builder(weights);
    final root = b.build(topology);
    final unused = weights.keys.toSet().difference(b.usedWeights);
    if (unused.isNotEmpty) {
      throw ModelFormatException(
        'unused weights: ${unused.take(5).join(', ')}',
      );
    }
    if (b.inputSize == null) throw ModelFormatException('no input shape');
    return TfjsLayersModel._(root, b.inputSize!);
  }

  /// Runs the model on an [inputSize]×[inputSize]×3 tensor and returns the
  /// output vector.
  Float32List predict(Tensor input) {
    if (input.h != inputSize || input.w != inputSize || input.c != 3) {
      throw ArgumentError(
        'input must be ${inputSize}x${inputSize}x3, got ${input.h}x${input.w}x${input.c}',
      );
    }
    return _root.run([input]).data;
  }
}

Map<String, Float32List> _readWeights(Object? manifest, Uint8List bytes) {
  if (manifest is! List) throw ModelFormatException('no weightsManifest');
  final out = <String, Float32List>{};
  var offset = 0;
  // Copy so the float view is aligned regardless of the source buffer.
  final buf = Uint8List.fromList(bytes).buffer;
  for (final group in manifest) {
    for (final w in (group as Map<String, dynamic>)['weights'] as List) {
      final spec = w as Map<String, dynamic>;
      if (spec['dtype'] != 'float32' || spec['quantization'] != null) {
        throw ModelFormatException(
          'weight ${spec['name']}: only unquantized float32 is supported',
        );
      }
      final shape = (spec['shape'] as List).cast<int>();
      final n = shape.fold<int>(1, (a, b) => a * b);
      if (offset + n * 4 > bytes.length) {
        throw ModelFormatException('weights.bin is too short');
      }
      out[spec['name'] as String] = Float32List.view(buf, offset, n);
      offset += n * 4;
    }
  }
  if (offset != bytes.length) {
    throw ModelFormatException(
      'weights.bin has ${bytes.length} bytes, manifest needs $offset',
    );
  }
  return out;
}

class _Builder {
  _Builder(this.weights);

  final Map<String, Float32List> weights;
  final usedWeights = <String>{};
  int? inputSize;

  Float32List weight(String layer, String param, int expectedLength) {
    final suffix = '$layer/$param';
    final matches = weights.keys
        .where((k) => k == suffix || k.endsWith('/$suffix'))
        .toList();
    if (matches.length != 1) {
      throw ModelFormatException(
        'weight $suffix: found ${matches.length} matches',
      );
    }
    final w = weights[matches.single]!;
    if (w.length != expectedLength) {
      throw ModelFormatException(
        'weight $suffix has ${w.length} values, expected $expectedLength',
      );
    }
    usedWeights.add(matches.single);
    return w;
  }

  void noteInputShape(Map<String, dynamic> cfg) {
    final shape = cfg['batch_input_shape'] ?? cfg['batch_shape'];
    if (shape is List && shape.length == 4 && inputSize == null) {
      if (shape[1] != shape[2] || shape[3] != 3) {
        throw ModelFormatException('unsupported input shape $shape');
      }
      inputSize = shape[1] as int;
    }
  }

  _Op build(Map<String, dynamic> layer) {
    final cls = layer['class_name'] as String;
    final rawCfg = layer['config'];
    final cfg = rawCfg is Map<String, dynamic>
        ? rawCfg
        : <String, dynamic>{'layers': rawCfg};
    final name = (cfg['name'] ?? layer['name'] ?? cls) as String;
    noteInputShape(cfg);
    switch (cls) {
      case 'Sequential':
        return _SequentialOp(name, [
          for (final l in cfg['layers'] as List)
            build(l as Map<String, dynamic>),
        ]);
      case 'Model':
      case 'Functional':
        return _buildGraph(name, cfg);
      default:
        return _leaf(cls, name, cfg);
    }
  }

  // Channel count flows through the network only at run time, so leaf ops
  // validate weight sizes lazily against the kernel shape they declare.
  _Op _leaf(String cls, String name, Map<String, dynamic> cfg) {
    switch (cls) {
      case 'InputLayer':
      case 'Dropout':
      case 'Flatten':
        return _IdentityOp(name, flatten: cls == 'Flatten');
      case 'ZeroPadding2D':
        return _ZeroPadOp(name, _padding(cfg['padding']));
      case 'Conv2D':
        return _ConvOp.fromConfig(this, name, cfg);
      case 'DepthwiseConv2D':
        return _DepthwiseOp.fromConfig(this, name, cfg);
      case 'BatchNormalization':
        return _BatchNormOp.fromConfig(this, name, cfg);
      case 'ReLU':
        if ((cfg['negative_slope'] ?? 0) != 0 || (cfg['threshold'] ?? 0) != 0) {
          throw ModelFormatException('$name: leaky/threshold ReLU unsupported');
        }
        return _ActivationOp(
          name,
          'relu',
          (cfg['max_value'] as num?)?.toDouble(),
        );
      case 'Activation':
        return _ActivationOp(name, cfg['activation'] as String, null);
      case 'Add':
        return _AddOp(name);
      case 'GlobalAveragePooling2D':
        return _GapOp(name);
      case 'Dense':
        return _DenseOp(this, name, cfg);
      default:
        throw ModelFormatException('unsupported layer $cls ($name)');
    }
  }

  List<List<int>> _padding(Object? p) {
    if (p is int) {
      return [
        [p, p],
        [p, p],
      ];
    }
    if (p is List && p.length == 2 && p[0] is int) {
      return [
        [p[0] as int, p[0] as int],
        [p[1] as int, p[1] as int],
      ];
    }
    if (p is List && p.length == 2) {
      return [(p[0] as List).cast<int>(), (p[1] as List).cast<int>()];
    }
    throw ModelFormatException('bad padding $p');
  }

  _Op _buildGraph(String name, Map<String, dynamic> cfg) {
    final nodes = <_GraphNode>[];
    for (final l in cfg['layers'] as List) {
      final layer = l as Map<String, dynamic>;
      final layerName = layer['name'] as String;
      final inbound = layer['inbound_nodes'] as List? ?? const [];
      if (inbound.length > 1) {
        throw ModelFormatException('$layerName: shared layers unsupported');
      }
      final inputs = <String>[];
      if (inbound.isNotEmpty) {
        final node = inbound.single;
        if (node is! List) {
          throw ModelFormatException(
            '$layerName: unsupported inbound_nodes format (Keras 3?)',
          );
        }
        for (final ref in node) {
          inputs.add((ref as List)[0] as String);
        }
      }
      nodes.add(_GraphNode(layerName, inputs, build(layer)));
    }
    String ref(Object? list) {
      final l = list as List;
      if (l.length != 1) throw ModelFormatException('$name: one input/output');
      return (l.single as List)[0] as String;
    }

    return _GraphOp(
      name,
      nodes,
      ref(cfg['input_layers']),
      ref(cfg['output_layers']),
    );
  }
}

class _GraphNode {
  _GraphNode(this.name, this.inputs, this.op);
  final String name;
  final List<String> inputs;
  final _Op op;
}

class _SequentialOp extends _Op {
  _SequentialOp(super.name, this.ops);
  final List<_Op> ops;

  @override
  Tensor run(List<Tensor> inputs) {
    var x = inputs.single;
    for (final op in ops) {
      x = op.run([x]);
    }
    return x;
  }
}

class _GraphOp extends _Op {
  _GraphOp(super.name, this.nodes, this.input, this.output) {
    for (final n in nodes) {
      for (final i in n.inputs) {
        _consumers[i] = (_consumers[i] ?? 0) + 1;
      }
    }
  }

  final List<_GraphNode> nodes;
  final String input;
  final String output;
  final _consumers = <String, int>{};

  @override
  Tensor run(List<Tensor> inputs) {
    final values = <String, Tensor>{};
    final remaining = Map.of(_consumers);
    for (final n in nodes) {
      final Tensor out;
      if (n.name == input) {
        out = inputs.single;
      } else {
        final args = <Tensor>[];
        for (final i in n.inputs) {
          final t = values[i];
          if (t == null) {
            throw StateError('$name: $i not computed before ${n.name}');
          }
          args.add(t);
          // Free intermediate tensors as soon as their last consumer ran.
          if ((remaining[i] = remaining[i]! - 1) == 0 && i != output) {
            values.remove(i);
          }
        }
        out = n.op.run(args);
      }
      values[n.name] = out;
    }
    final result = values[output];
    if (result == null) throw StateError('$name: output $output missing');
    return result;
  }
}

class _IdentityOp extends _Op {
  _IdentityOp(super.name, {this.flatten = false});
  final bool flatten;

  @override
  Tensor run(List<Tensor> inputs) {
    final x = inputs.single;
    return flatten ? Tensor(1, 1, x.data.length, x.data) : x;
  }
}

class _ZeroPadOp extends _Op {
  _ZeroPadOp(super.name, this.pad);
  final List<List<int>> pad;

  @override
  Tensor run(List<Tensor> inputs) {
    final x = inputs.single;
    final top = pad[0][0],
        bottom = pad[0][1],
        left = pad[1][0],
        right = pad[1][1];
    final out = Tensor(x.h + top + bottom, x.w + left + right, x.c);
    final rowLen = x.w * x.c;
    for (var y = 0; y < x.h; y++) {
      final dst = ((y + top) * out.w + left) * x.c;
      out.data.setRange(dst, dst + rowLen, x.data, y * rowLen);
    }
    return out;
  }
}

/// Output size and leading padding for one spatial dimension.
(int, int) _geometry(int input, int k, int stride, String padding) {
  if (padding == 'valid') return ((input - k) ~/ stride + 1, 0);
  if (padding == 'same') {
    final out = (input + stride - 1) ~/ stride;
    final total = math.max((out - 1) * stride + k - input, 0);
    return (out, total ~/ 2);
  }
  throw ModelFormatException('unsupported padding $padding');
}

void _checkCommonConv(String name, Map<String, dynamic> cfg) {
  final dil = cfg['dilation_rate'];
  if (dil is List && (dil[0] != 1 || dil[1] != 1)) {
    throw ModelFormatException('$name: dilation unsupported');
  }
  if ((cfg['data_format'] ?? 'channels_last') != 'channels_last') {
    throw ModelFormatException('$name: channels_first unsupported');
  }
}

String _activation(String name, Object? a) {
  final act = (a ?? 'linear') as String;
  if (!const {'linear', 'relu', 'relu6', 'softmax', 'sigmoid'}.contains(act)) {
    throw ModelFormatException('$name: activation $act unsupported');
  }
  return act;
}

void _applyActivation(String act, Float32List d, [double? maxValue]) {
  switch (act) {
    case 'linear':
      return;
    case 'relu':
    case 'relu6':
      final cap = act == 'relu6' ? 6.0 : (maxValue ?? double.infinity);
      for (var i = 0; i < d.length; i++) {
        final v = d[i];
        d[i] = v < 0 ? 0 : (v > cap ? cap : v);
      }
    case 'sigmoid':
      for (var i = 0; i < d.length; i++) {
        d[i] = 1 / (1 + math.exp(-d[i]));
      }
    case 'softmax':
      var max = -double.infinity;
      for (final v in d) {
        if (v > max) max = v;
      }
      var sum = 0.0;
      for (var i = 0; i < d.length; i++) {
        final e = math.exp(d[i] - max);
        d[i] = e;
        sum += e;
      }
      for (var i = 0; i < d.length; i++) {
        d[i] = d[i] / sum;
      }
  }
}

class _ConvOp extends _Op {
  _ConvOp(
    super.name,
    this.kh,
    this.kw,
    this.cin,
    this.cout,
    this.sy,
    this.sx,
    this.padding,
    this.kernel,
    this.bias,
    this.activation,
  );

  factory _ConvOp.fromConfig(
    _Builder b,
    String name,
    Map<String, dynamic> cfg,
  ) {
    _checkCommonConv(name, cfg);
    final k = (cfg['kernel_size'] as List).cast<int>();
    final s = (cfg['strides'] as List? ?? const [1, 1]).cast<int>();
    final cout = cfg['filters'] as int;
    // cin is not in the config; infer it from the kernel size.
    final kernelName = b.weights.keys.firstWhere(
      (n) => n == '$name/kernel' || n.endsWith('/$name/kernel'),
      orElse: () => throw ModelFormatException('$name: no kernel'),
    );
    final cin = b.weights[kernelName]!.length ~/ (k[0] * k[1] * cout);
    final kernel = b.weight(name, 'kernel', k[0] * k[1] * cin * cout);
    final bias = (cfg['use_bias'] ?? true) == true
        ? b.weight(name, 'bias', cout)
        : null;
    return _ConvOp(
      name,
      k[0],
      k[1],
      cin,
      cout,
      s[0],
      s[1],
      cfg['padding'] as String? ?? 'valid',
      kernel,
      bias,
      _activation(name, cfg['activation']),
    );
  }

  final int kh, kw, cin, cout, sy, sx;
  final String padding;
  final Float32List kernel; // [kh, kw, cin, cout]
  final Float32List? bias;
  final String activation;

  @override
  Tensor run(List<Tensor> inputs) {
    final x = inputs.single;
    if (x.c != cin) {
      throw StateError('$name: expected $cin channels, got ${x.c}');
    }
    final (oh, padTop) = _geometry(x.h, kh, sy, padding);
    final (ow, padLeft) = _geometry(x.w, kw, sx, padding);
    final out = Tensor(oh, ow, cout);
    final o = out.data, xi = x.data, k = kernel;
    if (bias != null) {
      for (var p = 0; p < oh * ow; p++) {
        o.setRange(p * cout, (p + 1) * cout, bias!);
      }
    }
    if (kh == 1 && kw == 1 && sy == 1 && sx == 1) {
      // Pointwise convolution: a matrix product, skipping zero activations
      // (common after ReLU).
      final n = x.h * x.w;
      for (var p = 0; p < n; p++) {
        final xb = p * cin, ob = p * cout;
        for (var ci = 0; ci < cin; ci++) {
          final v = xi[xb + ci];
          if (v == 0) continue;
          final kb = ci * cout;
          for (var co = 0; co < cout; co++) {
            o[ob + co] += v * k[kb + co];
          }
        }
      }
    } else {
      for (var oy = 0; oy < oh; oy++) {
        for (var ox = 0; ox < ow; ox++) {
          final ob = (oy * ow + ox) * cout;
          for (var ky = 0; ky < kh; ky++) {
            final iy = oy * sy + ky - padTop;
            if (iy < 0 || iy >= x.h) continue;
            for (var kx = 0; kx < kw; kx++) {
              final ix = ox * sx + kx - padLeft;
              if (ix < 0 || ix >= x.w) continue;
              final xb = (iy * x.w + ix) * cin;
              final kb0 = (ky * kw + kx) * cin;
              for (var ci = 0; ci < cin; ci++) {
                final v = xi[xb + ci];
                if (v == 0) continue;
                final kb = (kb0 + ci) * cout;
                for (var co = 0; co < cout; co++) {
                  o[ob + co] += v * k[kb + co];
                }
              }
            }
          }
        }
      }
    }
    _applyActivation(activation, o);
    return out;
  }
}

class _DepthwiseOp extends _Op {
  _DepthwiseOp(
    super.name,
    this.kh,
    this.kw,
    this.cin,
    this.sy,
    this.sx,
    this.padding,
    this.kernel,
    this.bias,
    this.activation,
  );

  factory _DepthwiseOp.fromConfig(
    _Builder b,
    String name,
    Map<String, dynamic> cfg,
  ) {
    _checkCommonConv(name, cfg);
    if ((cfg['depth_multiplier'] ?? 1) != 1) {
      throw ModelFormatException('$name: depth_multiplier != 1 unsupported');
    }
    final k = (cfg['kernel_size'] as List).cast<int>();
    final s = (cfg['strides'] as List? ?? const [1, 1]).cast<int>();
    final kernelName = b.weights.keys.firstWhere(
      (n) =>
          n == '$name/depthwise_kernel' ||
          n.endsWith('/$name/depthwise_kernel'),
      orElse: () => throw ModelFormatException('$name: no depthwise_kernel'),
    );
    final cin = b.weights[kernelName]!.length ~/ (k[0] * k[1]);
    final kernel = b.weight(name, 'depthwise_kernel', k[0] * k[1] * cin);
    final bias = (cfg['use_bias'] ?? true) == true
        ? b.weight(name, 'bias', cin)
        : null;
    return _DepthwiseOp(
      name,
      k[0],
      k[1],
      cin,
      s[0],
      s[1],
      cfg['padding'] as String? ?? 'valid',
      kernel,
      bias,
      _activation(name, cfg['activation']),
    );
  }

  final int kh, kw, cin, sy, sx;
  final String padding;
  final Float32List kernel; // [kh, kw, cin, 1]
  final Float32List? bias;
  final String activation;

  @override
  Tensor run(List<Tensor> inputs) {
    final x = inputs.single;
    final c = cin;
    if (x.c != c) throw StateError('$name: expected $c channels, got ${x.c}');
    final (oh, padTop) = _geometry(x.h, kh, sy, padding);
    final (ow, padLeft) = _geometry(x.w, kw, sx, padding);
    final out = Tensor(oh, ow, c);
    final o = out.data, xi = x.data, k = kernel;
    for (var oy = 0; oy < oh; oy++) {
      for (var ox = 0; ox < ow; ox++) {
        final ob = (oy * ow + ox) * c;
        if (bias != null) o.setRange(ob, ob + c, bias!);
        for (var ky = 0; ky < kh; ky++) {
          final iy = oy * sy + ky - padTop;
          if (iy < 0 || iy >= x.h) continue;
          for (var kx = 0; kx < kw; kx++) {
            final ix = ox * sx + kx - padLeft;
            if (ix < 0 || ix >= x.w) continue;
            final xb = (iy * x.w + ix) * c;
            final kb = (ky * kw + kx) * c;
            for (var ci = 0; ci < c; ci++) {
              o[ob + ci] += xi[xb + ci] * k[kb + ci];
            }
          }
        }
      }
    }
    _applyActivation(activation, o);
    return out;
  }
}

class _BatchNormOp extends _Op {
  _BatchNormOp(super.name, this.scale, this.shift);

  // Fold mean, variance, gamma and beta into one scale and shift per channel.
  factory _BatchNormOp.fromConfig(
    _Builder b,
    String name,
    Map<String, dynamic> cfg,
  ) {
    final axis = cfg['axis'];
    final axisOk =
        axis == -1 ||
        axis == 3 ||
        (axis is List && axis.length == 1 && (axis[0] == -1 || axis[0] == 3));
    if (!axisOk) throw ModelFormatException('$name: axis $axis unsupported');
    final meanName = b.weights.keys.firstWhere(
      (n) => n == '$name/moving_mean' || n.endsWith('/$name/moving_mean'),
      orElse: () => throw ModelFormatException('$name: no moving_mean'),
    );
    final c = b.weights[meanName]!.length;
    final mean = b.weight(name, 'moving_mean', c);
    final variance = b.weight(name, 'moving_variance', c);
    final gamma = (cfg['scale'] ?? true) == true
        ? b.weight(name, 'gamma', c)
        : null;
    final beta = (cfg['center'] ?? true) == true
        ? b.weight(name, 'beta', c)
        : null;
    final eps = (cfg['epsilon'] as num? ?? 1e-3).toDouble();
    final scale = Float32List(c);
    final shift = Float32List(c);
    for (var i = 0; i < c; i++) {
      final s = (gamma?[i] ?? 1) / math.sqrt(variance[i] + eps);
      scale[i] = s;
      shift[i] = (beta?[i] ?? 0) - mean[i] * s;
    }
    return _BatchNormOp(name, scale, shift);
  }

  final Float32List scale;
  final Float32List shift;

  @override
  Tensor run(List<Tensor> inputs) {
    final x = inputs.single;
    final c = scale.length;
    if (x.c != c) throw StateError('$name: expected $c channels, got ${x.c}');
    final out = Tensor(x.h, x.w, c);
    final o = out.data, d = x.data;
    for (var i = 0; i < d.length; i += c) {
      for (var ci = 0; ci < c; ci++) {
        o[i + ci] = d[i + ci] * scale[ci] + shift[ci];
      }
    }
    return out;
  }
}

class _ActivationOp extends _Op {
  _ActivationOp(super.name, String act, this.maxValue)
    : activation = _activation(name, act);

  final String activation;
  final double? maxValue;

  @override
  Tensor run(List<Tensor> inputs) {
    final x = inputs.single;
    final out = Tensor(x.h, x.w, x.c, Float32List.fromList(x.data));
    _applyActivation(activation, out.data, maxValue);
    return out;
  }
}

class _AddOp extends _Op {
  _AddOp(super.name);

  @override
  Tensor run(List<Tensor> inputs) {
    final first = inputs.first;
    final out = Tensor(
      first.h,
      first.w,
      first.c,
      Float32List.fromList(first.data),
    );
    for (final t in inputs.skip(1)) {
      if (t.data.length != out.data.length) {
        throw StateError('$name: shape mismatch');
      }
      for (var i = 0; i < t.data.length; i++) {
        out.data[i] += t.data[i];
      }
    }
    return out;
  }
}

class _GapOp extends _Op {
  _GapOp(super.name);

  @override
  Tensor run(List<Tensor> inputs) {
    final x = inputs.single;
    final out = Float64List(x.c);
    for (var i = 0; i < x.data.length; i += x.c) {
      for (var ci = 0; ci < x.c; ci++) {
        out[ci] += x.data[i + ci];
      }
    }
    final n = x.h * x.w;
    return Tensor(
      1,
      1,
      x.c,
      Float32List.fromList([for (final v in out) v / n]),
    );
  }
}

class _DenseOp extends _Op {
  _DenseOp(_Builder b, String name, Map<String, dynamic> cfg)
    : units = cfg['units'] as int,
      activation = _activation(name, cfg['activation']),
      super(name) {
    final kernelName = b.weights.keys.firstWhere(
      (n) => n == '$name/kernel' || n.endsWith('/$name/kernel'),
      orElse: () => throw ModelFormatException('$name: no kernel'),
    );
    inputs = b.weights[kernelName]!.length ~/ units;
    kernel = b.weight(name, 'kernel', inputs * units);
    bias = (cfg['use_bias'] ?? true) == true
        ? b.weight(name, 'bias', units)
        : null;
  }

  final int units;
  final String activation;
  late final int inputs;
  late final Float32List kernel; // [inputs, units]
  late final Float32List? bias;

  @override
  Tensor run(List<Tensor> xs) {
    final x = xs.single.data;
    if (x.length != inputs) {
      throw StateError('$name: expected $inputs inputs, got ${x.length}');
    }
    final o = Float32List(units);
    if (bias != null) o.setAll(0, bias!);
    for (var i = 0; i < inputs; i++) {
      final v = x[i];
      if (v == 0) continue;
      final kb = i * units;
      for (var u = 0; u < units; u++) {
        o[u] += v * kernel[kb + u];
      }
    }
    _applyActivation(activation, o);
    return Tensor(1, 1, units, o);
  }
}
