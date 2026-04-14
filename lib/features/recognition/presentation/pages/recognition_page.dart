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
  // Which model family is shown in the tab bar (FBH / PCH / PDB).
  String _activeGroup = 'FBH';
  // Which version's boxes are drawn on the image overlay.
  ModelVersion _overlayVersion = ModelVersion.new_;

  Future<void> _pickImage(
    BuildContext context, {
    required bool fromCamera,
  }) async {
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
          final overlayModel = _overlayVersion == ModelVersion.old
              ? ModelCase.oldFor(_activeGroup)
              : ModelCase.newFor(_activeGroup);

          return Column(
            children: [
              // ── Image + overlay ────────────────────────────────────────
              Expanded(
                flex: 3,
                child: _ImageSection(state: state, activeModel: overlayModel),
              ),

              // ── Group tabs + overlay toggle ────────────────────────────
              if (state.status.isSuccess) ...[
                _GroupTabBar(
                  activeGroup: _activeGroup,
                  results: state.results,
                  onSelected: (g) => setState(() => _activeGroup = g),
                ),
                _OverlayToggle(
                  version: _overlayVersion,
                  onChanged: (v) => setState(() => _overlayVersion = v),
                ),
              ],

              // ── Side-by-side comparison ────────────────────────────────
              Expanded(
                flex: 2,
                child: state.status.isSuccess
                    ? _ComparisonPanel(
                        group: _activeGroup,
                        results: state.results,
                      )
                    : const SizedBox.shrink(),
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
// Shows the selected image with bounding boxes for the chosen version overlay.

class _ImageSection extends StatelessWidget {
  final RecognitionState state;
  final ModelCase activeModel; // which version's boxes to draw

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
              state.status.isLoadingImage
                  ? 'Opening image…'
                  : 'Running inference…',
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

  const _ImageWithOverlay({required this.imageFile, required this.detections});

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
        _imgWidth = info.image.width.toDouble();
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

// ── Group tab bar ─────────────────────────────────────────────────────────────
// Three tabs: FBH | PCH | PDB — each shows combined old+new counts.

class _GroupTabBar extends StatelessWidget {
  final String activeGroup;
  final Map<ModelCase, List<DetectionEntity>> results;
  final ValueChanged<String> onSelected;

  const _GroupTabBar({
    required this.activeGroup,
    required this.results,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: ModelCase.baseLabels.map((base) {
          final oldCount = results[ModelCase.oldFor(base)]?.length ?? 0;
          final newCount = results[ModelCase.newFor(base)]?.length ?? 0;
          final total = oldCount + newCount;
          final isActive = base == activeGroup;
          return GestureDetector(
            onTap: () => onSelected(base),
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
                '$base  ($total)',
                style: TextStyle(
                  color: isActive ? Colors.white : Colors.black87,
                  fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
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

// ── Overlay version toggle ────────────────────────────────────────────────────
// Small pill toggle to choose which model's boxes to draw on the image.

class _OverlayToggle extends StatelessWidget {
  final ModelVersion version;
  final ValueChanged<ModelVersion> onChanged;

  const _OverlayToggle({required this.version, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Text(
            'Overlay: ',
            style: TextStyle(fontSize: 12, color: Colors.black54),
          ),
          _pill(
            context,
            label: 'Old',
            active: version == ModelVersion.old,
            color: Colors.orange.shade700,
            onTap: () => onChanged(ModelVersion.old),
          ),
          const SizedBox(width: 6),
          _pill(
            context,
            label: 'New',
            active: version == ModelVersion.new_,
            color: Colors.blue.shade700,
            onTap: () => onChanged(ModelVersion.new_),
          ),
        ],
      ),
    );
  }

  Widget _pill(
    BuildContext context, {
    required String label,
    required bool active,
    required Color color,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(
          color: active ? color : Colors.grey.shade200,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? Colors.white : Colors.black54,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

// ── Side-by-side comparison panel ────────────────────────────────────────────
// Left column = Old model results, Right column = New model results.

class _ComparisonPanel extends StatelessWidget {
  final String group;
  final Map<ModelCase, List<DetectionEntity>> results;

  const _ComparisonPanel({required this.group, required this.results});

  @override
  Widget build(BuildContext context) {
    final oldDets = results[ModelCase.oldFor(group)] ?? [];
    final newDets = results[ModelCase.newFor(group)] ?? [];

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: _ResultColumn(
            label: 'Old',
            count: oldDets.length,
            detections: oldDets,
            headerColor: Colors.orange.shade700,
          ),
        ),
        VerticalDivider(width: 1, color: Colors.grey.shade300),
        Expanded(
          child: _ResultColumn(
            label: 'New',
            count: newDets.length,
            detections: newDets,
            headerColor: Colors.blue.shade700,
          ),
        ),
      ],
    );
  }
}

class _ResultColumn extends StatelessWidget {
  final String label;
  final int count;
  final List<DetectionEntity> detections;
  final Color headerColor;

  const _ResultColumn({
    required this.label,
    required this.count,
    required this.detections,
    required this.headerColor,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Header row
        Container(
          width: double.infinity,
          color: headerColor.withValues(alpha: 0.1),
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          child: Text(
            '$label  ($count)',
            style: TextStyle(
              color: headerColor,
              fontWeight: FontWeight.bold,
              fontSize: 13,
            ),
          ),
        ),
        // Detection chips
        Expanded(
          child: detections.isEmpty
              ? const Padding(
                  padding: EdgeInsets.all(10),
                  child: Text(
                    'No detections.',
                    style: TextStyle(color: Colors.grey, fontSize: 12),
                  ),
                )
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(8),
                  child: Wrap(
                    spacing: 4,
                    runSpacing: 4,
                    children: detections
                        .map(
                          (d) => Chip(
                            label: Text(
                              '${d.clsName}\n${d.scoreLabel}',
                              style: const TextStyle(fontSize: 11),
                            ),
                            backgroundColor: headerColor.withValues(
                              alpha: 0.08,
                            ),
                            side: BorderSide(
                              color: headerColor.withValues(alpha: 0.3),
                            ),
                            padding: EdgeInsets.zero,
                            labelPadding: const EdgeInsets.symmetric(
                              horizontal: 6,
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ),
        ),
      ],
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
