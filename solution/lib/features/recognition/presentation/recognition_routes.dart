// presentation/recognition_routes.dart
import 'package:go_router/go_router.dart';

import 'pages/recognition_page.dart';

/// Route paths for the recognition feature.
abstract class RecognitionPaths {
  static const recognition = '/recognition';
}

/// GoRoutes to be registered in the root router configuration.
final recognitionRoutes = <RouteBase>[
  GoRoute(
    path: RecognitionPaths.recognition,
    builder: (context, state) => const RecognitionPage(),
  ),
];
