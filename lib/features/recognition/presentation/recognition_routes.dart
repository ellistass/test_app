// presentation/recognition_routes.dart
//
// GoRoutes to be registered in the root router configuration.
// Each route wraps its page in a BlocProvider so the bloc is scoped to
// the page lifecycle (auto-disposed when popped).
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';

import 'bloc/recognition_bloc.dart';
import 'pages/recognition_page.dart';

/// Route paths for the recognition feature.
abstract class RecognitionPaths {
  static const recognition = '/recognition';
}

/// GoRoutes to be merged into the root router configuration.
final recognitionRoutes = <RouteBase>[
  GoRoute(
    path: RecognitionPaths.recognition,
    builder: (context, state) => BlocProvider(
      create: (_) => GetIt.instance<RecognitionBloc>(),
      child: const RecognitionPage(),
    ),
  ),
];
