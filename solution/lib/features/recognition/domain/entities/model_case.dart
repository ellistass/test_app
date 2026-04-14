// domain/entities/model_case.dart

enum ModelCase {
  fbh(assetPath: 'assets/models/FBH_int8.tflite', label: 'FBH'),
  pch(assetPath: 'assets/models/PCH_int8.tflite', label: 'PCH'),
  pdb(assetPath: 'assets/models/PDB_int8.tflite', label: 'PDB');

  const ModelCase({required this.assetPath, required this.label});

  final String assetPath;
  final String label;
}

/// The only preprocessing strategy used by all three models.
/// STRETCH_RGB255: divide every channel by 255.0 → output range [0.0, 1.0].
/// No mean subtraction. No std division. Channel order stays RGB. Layout HWC.
enum Preprocess { stretchRgb255 }
