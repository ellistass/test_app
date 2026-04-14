// core/di/injection.dart
//
// Central DI wiring. Call [setupDependencies] from main() before runApp().
import 'package:get_it/get_it.dart';

import 'modules/recognition_di.dart';

/// The global service locator instance.
final GetIt getIt = GetIt.instance;

/// Registers all feature dependencies.
/// Must be called once, after [WidgetsFlutterBinding.ensureInitialized()].
Future<void> setupDependencies() async {
  registerRecognition(getIt);
}
