import 'dart:async';
import 'dart:typed_data';

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderAbstractViewport;

import '../app.dart';
import '../config.dart';
import '../scanner/classifier.dart';
import '../scanner/picker.dart';
import '../scanner/preprocess.dart';
import 'strings.dart';
import 'widgets.dart';

sealed class _ScanState {
  const _ScanState();
}

class _Idle extends _ScanState {
  const _Idle([this.message]);

  /// Neutral note (e.g. "cancelled") or an error to show above the buttons.
  final String? message;
}

class _Analyzing extends _ScanState {
  const _Analyzing(this.photo);
  final Uint8List photo;
}

class _Done extends _ScanState {
  const _Done(this.photo, this.outcome);
  final Uint8List photo;
  final ScanOutcome outcome;
}

class _Failed extends _ScanState {
  const _Failed(this.message, [this.photo]);
  final String message;
  final Uint8List? photo;
}

class ScannerScreen extends StatefulWidget {
  const ScannerScreen({
    super.key,
    required this.loadClassifier,
    required this.pickImage,
  });

  final Future<FoodClassifier> Function() loadClassifier;
  final PickImage pickImage;

  @override
  State<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends State<ScannerScreen> {
  FoodClassifier? _classifier;
  Object? _modelError;
  _ScanState _state = const _Idle();
  bool _picking = false;
  final _scroll = ScrollController();
  final _resultKey = GlobalKey();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  /// Scrolls just enough to show the answer under the preview, but never so
  /// far that its heading leaves the screen.
  void _revealResult() {
    final ro = _resultKey.currentContext?.findRenderObject();
    if (ro == null || !ro.attached || !_scroll.hasClients) return;
    final viewport = RenderAbstractViewport.of(ro);
    final top = viewport.getOffsetToReveal(ro, 0).offset - 8;
    final bottom = viewport.getOffsetToReveal(ro, 1).offset;
    final pos = _scroll.position;
    final target = math
        .min(top, bottom)
        .clamp(pos.minScrollExtent, pos.maxScrollExtent);
    if (target > pos.pixels) {
      _scroll.animateTo(
        target,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOut,
      );
    }
  }

  void _setState(_ScanState next) {
    setState(() => _state = next);
    if (next is _Done || next is _Failed) {
      // The preview pushes the answer below the fold on phones: scroll to it.
      WidgetsBinding.instance.addPostFrameCallback((_) => _revealResult());
    }
  }

  @override
  void initState() {
    super.initState();
    widget.loadClassifier().then(
      (c) {
        if (mounted) setState(() => _classifier = c);
      },
      onError: (Object e) {
        debugPrint('scanner model load failed: $e');
        if (mounted) setState(() => _modelError = e);
      },
    );
    if (widget.pickImage == pickImageWithPlugin) {
      retrieveLostPhoto().then((bytes) {
        if (bytes != null && mounted) _analyze(bytes);
      }, onError: (_) {});
    }
  }

  Future<void> _pick(PhotoSource source) async {
    if (_picking) return;
    _picking = true;
    try {
      final bytes = await widget.pickImage(source);
      if (!mounted) return;
      if (bytes == null) {
        // Cancelled: keep the previous result if there is one.
        if (_state is _Idle || _state is _Failed) {
          _setState(const _Idle(S.cancelled));
        }
        return;
      }
      await _analyze(bytes);
    } on PickFailure catch (e) {
      if (!mounted) return;
      _setState(
        _Failed(switch (e.kind) {
          PickFailureKind.cameraDenied => S.cameraDenied,
          PickFailureKind.galleryDenied => S.galleryDenied,
          PickFailureKind.noCamera => S.noCamera,
          PickFailureKind.other => S.pickError,
        }),
      );
    } catch (e) {
      debugPrint('pick failed: $e');
      if (mounted) _setState(const _Failed(S.pickError));
    } finally {
      _picking = false;
    }
  }

  Future<void> _analyze(Uint8List bytes) async {
    final classifier = _classifier;
    if (classifier == null) return;
    _setState(_Analyzing(bytes));
    try {
      final ranked = await classifier.classify(bytes);
      if (!mounted) return;
      final outcome = interpret(ranked, AppScope.of(context).catalog);
      _setState(_Done(bytes, outcome));
    } on UnsupportedImageException {
      if (mounted) _setState(const _Failed(S.unsupportedImage));
    } catch (e) {
      debugPrint('classification failed: $e');
      if (mounted) _setState(_Failed(S.processingError, bytes));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ready = _classifier != null;
    final busy = _state is _Analyzing;
    final prototype =
        _classifier is TfjsFoodClassifier &&
        (_classifier as TfjsFoodClassifier).isPrototype;
    final state = _state;

    return Scaffold(
      appBar: AppBar(title: const Text(S.scannerTitle)),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: SingleChildScrollView(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(S.scannerIntro, style: theme.textTheme.bodyLarge),
                  const SizedBox(height: 16),
                  if (_modelError != null)
                    InfoBox(
                      text: S.modelError,
                      icon: Icons.error_outline,
                      color: theme.colorScheme.error,
                    )
                  else if (!ready)
                    const _Progress(S.modelLoading)
                  else
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            key: const Key('camera'),
                            onPressed: busy
                                ? null
                                : () => _pick(PhotoSource.camera),
                            icon: const Icon(Icons.photo_camera, size: 26),
                            label: const Text(S.camera),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: FilledButton.tonalIcon(
                            key: const Key('gallery'),
                            onPressed: busy
                                ? null
                                : () => _pick(PhotoSource.gallery),
                            icon: const Icon(Icons.photo_library, size: 26),
                            label: const Text(S.gallery),
                          ),
                        ),
                      ],
                    ),
                  const SizedBox(height: 16),
                  ..._stateWidgets(state, theme),
                  const SizedBox(height: 16),
                  InfoBox(
                    text: S.explanation,
                    icon: Icons.lightbulb_outline,
                    color: const Color(0xFFB7791F),
                  ),
                  const SizedBox(height: 16),
                  _ClassList(labels: _classifier?.labels),
                  if (prototype) ...[
                    const SizedBox(height: 12),
                    InfoBox(
                      text: S.prototypeNote,
                      icon: Icons.science_outlined,
                      color: theme.colorScheme.tertiary,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _stateWidgets(_ScanState state, ThemeData theme) {
    switch (state) {
      case _Idle(:final message):
        return [
          if (message != null)
            InfoBox(key: const Key('scan-message'), text: message),
        ];
      case _Analyzing(:final photo):
        return [
          _Preview(photo),
          const SizedBox(height: 12),
          const _Progress(S.analyzing),
        ];
      case _Failed(:final message, :final photo):
        return [
          if (photo != null) ...[_Preview(photo), const SizedBox(height: 12)],
          KeyedSubtree(
            key: _resultKey,
            child: InfoBox(
              key: const Key('scan-error'),
              text: message,
              icon: Icons.error_outline,
              color: theme.colorScheme.error,
            ),
          ),
        ];
      case _Done(:final photo, :final outcome):
        return [
          _Preview(photo),
          const SizedBox(height: 12),
          KeyedSubtree(
            key: _resultKey,
            child: _ResultCard(
              outcome,
              onRetake: () => _pick(PhotoSource.camera),
            ),
          ),
        ];
    }
  }
}

class _Progress extends StatelessWidget {
  const _Progress(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      const SizedBox(
        width: 24,
        height: 24,
        child: CircularProgressIndicator(strokeWidth: 3),
      ),
      const SizedBox(width: 12),
      Text(text, style: const TextStyle(fontSize: 17)),
    ],
  );
}

class _ClassList extends StatelessWidget {
  const _ClassList({required this.labels});
  final List<String>? labels;

  @override
  Widget build(BuildContext context) {
    final catalog = AppScope.of(context).catalog;
    final chips = <Widget>[];
    for (final label in labels ?? AppConfig.labelToSlug.keys) {
      final slug = AppConfig.labelToSlug[normalizeLabel(label)];
      final p = slug == null ? null : catalog.bySlug(slug);
      if (p == null) continue;
      chips.add(Chip(label: Text('${p.category.icon} ${p.category.name.kk}')));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          S.scannerClasses,
          style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        Wrap(spacing: 6, runSpacing: 6, children: chips),
      ],
    );
  }
}

class _Preview extends StatelessWidget {
  const _Preview(this.photo);
  final Uint8List photo;

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 320),
      child: AspectRatio(
        // The model looks at the centre square, so show exactly that.
        aspectRatio: 1,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: Image.memory(
            photo,
            key: const Key('preview'),
            fit: BoxFit.cover,
            gaplessPlayback: true,
            errorBuilder: (_, _, _) => const ColoredBox(
              color: Color(0xFFE7ECE6),
              child: Center(child: Icon(Icons.broken_image_outlined, size: 48)),
            ),
          ),
        ),
      ),
    ),
  );
}

class _ResultCard extends StatelessWidget {
  const _ResultCard(this.outcome, {required this.onRetake});
  final ScanOutcome outcome;
  final VoidCallback onRetake;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ctl = AppScope.of(context).controller;
    final catalog = AppScope.of(context).catalog;
    final p = outcome.product;

    String labelName(String label) {
      final slug = AppConfig.labelToSlug[normalizeLabel(label)];
      final prod = slug == null ? null : catalog.bySlug(slug);
      return prod == null
          ? label
          : '${prod.category.icon} ${prod.category.name.kk}';
    }

    final retryButtons = [
      OutlinedButton.icon(
        key: const Key('retake'),
        onPressed: onRetake,
        icon: const Icon(Icons.photo_camera),
        label: const Text(S.retake),
      ),
      const SizedBox(height: 10),
      OutlinedButton.icon(
        key: const Key('choose-manually'),
        onPressed: ctl.openCatalog,
        icon: const Icon(Icons.list),
        label: const Text(S.chooseManually),
      ),
    ];

    final List<Widget> head;
    switch (outcome.kind) {
      case ScanKind.recognized:
        head = [
          Text(S.recognized, style: theme.textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
            '${p!.category.icon} ${p.category.name.kk}',
            key: const Key('scan-result'),
            style: theme.textTheme.headlineMedium?.copyWith(
              fontWeight: FontWeight.w800,
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            S.confidence(outcome.top.score),
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            key: const Key('open-card'),
            onPressed: () => ctl.openProduct(p),
            icon: const Icon(Icons.article_outlined),
            label: const Text(S.openCard),
          ),
          const SizedBox(height: 10),
          ...retryButtons,
        ];
      case ScanKind.unsure:
        head = [
          Text(
            S.unsureTitle,
            key: const Key('scan-unsure'),
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            S.unsureBody(labelName(outcome.top.label), outcome.top.score),
            style: theme.textTheme.bodyLarge,
          ),
          const SizedBox(height: 14),
          ...retryButtons,
        ];
      case ScanKind.unknown:
        head = [
          Text(
            S.unknownTitle,
            key: const Key('scan-unknown'),
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            S.unknownBody(outcome.top.label),
            style: theme.textTheme.bodyLarge,
          ),
          const SizedBox(height: 14),
          ...retryButtons,
        ];
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ...head,
            const Divider(height: 28),
            Text(
              S.allGuesses,
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            for (final s in outcome.ranked.take(3))
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  children: [
                    SizedBox(
                      width: 130,
                      child: Text(
                        labelName(s.label),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: s.score,
                          minHeight: 12,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 52,
                      child: Text(
                        '${(s.score * 100).round()}%',
                        textAlign: TextAlign.right,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
