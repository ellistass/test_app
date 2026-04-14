// domain/entities/model_case.dart

/// Distinguishes old-model weights from new-model weights.
enum ModelVersion { old, new_ }

enum ModelCase {
  // ── Old weights ───────────────────────────────────────────────────────────
  fbhOld(
    assetPath: 'assets/old_models/FBH_int8.tflite',
    baseLabel: 'FBH',
    version: ModelVersion.old,
  ),
  pchOld(
    assetPath: 'assets/old_models/PCH_int8.tflite',
    baseLabel: 'PCH',
    version: ModelVersion.old,
  ),
  pdbOld(
    assetPath: 'assets/old_models/PDB_int8.tflite',
    baseLabel: 'PDB',
    version: ModelVersion.old,
  ),

  // ── New weights ───────────────────────────────────────────────────────────
  fbhNew(
    assetPath: 'assets/new_models/FBH_int8.tflite',
    baseLabel: 'FBH',
    version: ModelVersion.new_,
  ),
  pchNew(
    assetPath: 'assets/new_models/PCH_int8.tflite',
    baseLabel: 'PCH',
    version: ModelVersion.new_,
  ),
  pdbNew(
    assetPath: 'assets/new_models/PDB_int8.tflite',
    baseLabel: 'PDB',
    version: ModelVersion.new_,
  );

  const ModelCase({
    required this.assetPath,
    required this.baseLabel,
    required this.version,
  });

  final String assetPath;
  final String baseLabel;
  final ModelVersion version;

  /// Full display label e.g. "FBH (Old)" / "FBH (New)".
  String get label =>
      '$baseLabel (${version == ModelVersion.old ? 'Old' : 'New'})';

  /// The three unique model families across all values.
  static const List<String> baseLabels = ['FBH', 'PCH', 'PDB'];

  /// Returns the ModelCase matching [baseLabel] + [ModelVersion.old].
  static ModelCase oldFor(String base) => ModelCase.values.firstWhere(
    (m) => m.baseLabel == base && m.version == ModelVersion.old,
  );

  /// Returns the ModelCase matching [baseLabel] + [ModelVersion.new_].
  static ModelCase newFor(String base) => ModelCase.values.firstWhere(
    (m) => m.baseLabel == base && m.version == ModelVersion.new_,
  );
}

/// The only preprocessing strategy used by all three models.
/// STRETCH_RGB255: divide every channel by 255.0 → output range [0.0, 1.0].
/// No mean subtraction. No std division. Channel order stays RGB. Layout HWC.
enum Preprocess { stretchRgb255 }
