// // core/di/modules/recognition_di.dart
// //
// // Registration order: data sources → repositories → use cases → blocs/cubits.
// // Call registerRecognition() from core/di/injection.dart's setupDependencies().
// import 'package:get_it/get_it.dart';

// import '../../../../../flutter/lib/core/features/recognition/data/datasources/tflite_datasource.dart';
// import '../../../../../flutter/lib/core/features/recognition/data/datasources/tflite_datasource_impl.dart';
// import '../../../../../flutter/lib/core/features/recognition/data/repositories/recognition_repository_impl.dart';
// import '../../../../../flutter/lib/core/features/recognition/domain/repositories/recognition_repository.dart';
// import '../../../../../flutter/lib/core/features/recognition/domain/use_cases/run_inference_use_case.dart';
// import '../../../../../flutter/lib/core/features/recognition/presentation/bloc/recognition_bloc.dart';

// void registerRecognition(GetIt getIt) {
//   // ── Data sources ───────────────────────────────────────────────────────
//   // Singleton: one interpreter cache lives for the entire app session.
//   getIt.registerLazySingleton<TfliteDataSource>(
//     () => TfliteDataSourceImpl(),
//   );

//   // ── Repositories ───────────────────────────────────────────────────────
//   getIt.registerLazySingleton<RecognitionRepository>(
//     () => RecognitionRepositoryImpl(getIt()),
//   );

//   // ── Use cases ──────────────────────────────────────────────────────────
//   getIt.registerFactory<RunInferenceUseCase>(
//     () => RunInferenceUseCase(getIt()),
//   );

//   // ── Bloc ───────────────────────────────────────────────────────────────
//   // Factory: a fresh bloc for every page instance (avoids stale state).
//   getIt.registerFactory<RecognitionBloc>(
//     () => RecognitionBloc(getIt()),
//   );
// }
