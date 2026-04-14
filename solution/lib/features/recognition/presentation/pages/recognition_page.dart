// presentation/pages/recognition_page.dart
//
// Camera / gallery → run inference on all three models → show overlay + chips.
import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';

import '../../domain/entities/detection_entity.dart';
import '../../domain/entities/model_case.dart';
import '../bloc/recognition_bloc.dart';
import '../widgets/detection_overlay.dart';

class RecognitionPage extends StatefulWidget {
  const RecognitionPage({super.key});

  @override
  State<RecognitionPage> createState() => _RecognitionPageState();
}

class _RecognitionPageState extends State<RecognitionPage> {
  final _picker = ImagePicker();
  // Active model tab — user can toggle to see per-model results.
  ModelCase _activeModel = ModelCase.fbh;

  Future<void> _pickImage(BuildContext context, {required bool fromCamera}) async {
    final bloc = context.read<RecognitionBloc>();
    bloc.add(PickImageEvent(fromCamera: fromCamera));

    final picked = await _picker.pickImage(
      source: fromCamera ? ImageSource.camera : ImageSource.gallery,
      imageQuality: 100,
    );
    if (picked == null) {
      // User cancelled — reset to initial
      bloc.add(const ClearResultsEvent());
      return;
    }
    bloc.add(RunInferenceEvent(image: File(picked.path)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Orbit Recognition'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Clear',
            onPressed: () =>
                context.read<RecognitionBloc>().add(const ClearResultsEvent()),
          ),
        ],
      ),
      body: BlocConsumer<RecognitionBloc, RecognitionState>(
        listenWhen: (_, curr) => curr.status.isFailure,
        listener: (context, state) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(state.failure?.message ?? 'Inference failed.'),
              backgroundColor: Colors.red.shade700,
            ),
          );
        },
        builder: (context, state) {
          return Column(
            children: [
              // ── Image + overlay ────────────────────────────────────────
              Expanded(
                flex: 3,
                child: _ImageSection(
                  state: state,
                  activeModel: _activeModel,
                ),
              ),

              // ── Model tabs ─────────────────────────────────────────────
              if (state.status.isSuccess)
                _ModelTabBar(
                  active: _activeModel,
                  results: state.results,
                  onSelected: (m) => setState(() => _activeModel = m),
                ),

              // ── Detection chip list ────────────────────────────────────
              Expanded(
                flex: 2,
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: state.status.isSuccess
                      ? DetectionChipList(
                          detections: state.results[_activeModel] ?? [],
                        )
                      : const SizedBox.shrink(),
                ),
              ),

              // ── Action buttons ─────────────────────────────────────────
              _ActionButtons(onPick: _pickImage),
              const SizedBox(height: 16),
            ],
          );
        },
      ),
    );
  }
}

// ── Image section ─────────────────────────────────────────────────────────────

class _ImageSection extends StatelessWidget {
  final RecognitionState state;
  final ModelCase activeModel;

  const _ImageSection({required this.state, required this.activeModel});

  @override
  Widget build(BuildContext context) {
    if (state.status.isInitial) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.image_search, size: 64, color: Colors.grey),
            SizedBox(height: 12),
            Text(
              'Pick an image to run recognition',
              style: TextStyle(color: Colors.grey),
            ),
          ],
        ),
      );
    }

    if (state.status.isLoadingImage || state.status.isInferring) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 12),
            Text(
              state.status.isLoadingImage ? 'Opening image…' : 'Running inference…',
              style: const TextStyle(color: Colors.grey),
            ),
          ],
        ),
      );
    }

    final imageFile = state.selectedImage;
    if (imageFile == null) return const SizedBox.shrink();

    return _ImageWithOverlay(
      imageFile: imageFile,
      detections: state.results[activeModel] ?? [],
    );
  }
}

class _ImageWithOverlay extends StatefulWidget {
  final File imageFile;
  final List<DetectionEntity> detections;

  const _ImageWithOverlay({
    required this.imageFile,
    required this.detections,
  });

  @override
  State<_ImageWithOverlay> createState() => _ImageWithOverlayState();
}

class _ImageWithOverlayState extends State<_ImageWithOverlay> {
  double? _imgWidth;
  double? _imgHeight;

  @override
  void initState() {
    super.initState();
    _resolveSize();
  }

  @override
  void didUpdateWidget(_ImageWithOverlay old) {
    super.didUpdateWidget(old);
    if (old.imageFile.path != widget.imageFile.path) _resolveSize();
  }

  Future<void> _resolveSize() async {
    final completer = Completer<ImageInfo>();
    final image = FileImage(widget.imageFile);
    final stream = image.resolve(ImageConfiguration.empty);
    late ImageStreamListener listener;
    listener = ImageStreamListener((info, _) {
      if (!completer.isCompleted) completer.complete(info);
      stream.removeListener(listener);
    });
    stream.addListener(listener);
    final info = await completer.future;
    if (mounted) {
      setState(() {
        _imgWidth  = info.image.width.toDouble();
        _imgHeight = info.image.height.toDouble();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Image.file(widget.imageFile, fit: BoxFit.contain),
        if (_imgWidth != null && _imgHeight != null)
          DetectionOverlay(
            detections: widget.detections,
            imageWidth: _imgWidth!,
            imageHeight: _imgHeight!,
          ),
      ],
    );
  }
}

// ── Model tab bar ─────────────────────────────────────────────────────────────

class _ModelTabBar extends StatelessWidget {
  final ModelCase active;
  final Map<ModelCase, List<DetectionEntity>> results;
  final ValueChanged<ModelCase> onSelected;

  const _ModelTabBar({
    required this.active,
    required this.results,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: ModelCase.values.map((m) {
          final count = results[m]?.length ?? 0;
          final isActive = m == active;
          return GestureDetector(
            onTap: () => onSelected(m),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              margin: const EdgeInsets.symmetric(horizontal: 4),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              decoration: BoxDecoration(
                color: isActive
                    ? Theme.of(context).primaryColor
                    : Colors.grey.shade200,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                '${m.label}  ($count)',
                style: TextStyle(
                  color: isActive ? Colors.white : Colors.black87,
                  fontWeight:
                      isActive ? FontWeight.bold : FontWeight.normal,
                  fontSize: 13,
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }
}

// ── Action buttons ────────────────────────────────────────────────────────────

class _ActionButtons extends StatelessWidget {
  final Future<void> Function(BuildContext, {required bool fromCamera}) onPick;

  const _ActionButtons({required this.onPick});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Row(
        children: [
          Expanded(
            child: FilledButton.icon(
              icon: const Icon(Icons.photo_library),
              label: const Text('Gallery'),
              onPressed: () => onPick(context, fromCamera: false),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: FilledButton.icon(
              icon: const Icon(Icons.camera_alt),
              label: const Text('Camera'),
              onPressed: () => onPick(context, fromCamera: true),
            ),
          ),
        ],
      ),
    );
  }
}
