import 'package:flutter/foundation.dart' show defaultTargetPlatform, TargetPlatform;
import 'dart:ui';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'di/injection.dart';
import '../features/cloud/presentation/shell.dart';
import '../features/cloud/presentation/cubits.dart';

Future<void> bootstrap(bool dev) async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    final environment =
        appFlavor ??
        (defaultTargetPlatform == TargetPlatform.iOS
            ? const String.fromEnvironment('FOODPOINT_IOS_ENV')
            : '');
    if (environment != (dev ? 'dev' : 'prod')) {
      throw StateError('Flavor mismatch');
    }
    await Firebase.initializeApp();
    FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;
    PlatformDispatcher.instance.onError = (error, stack) {
      FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
      return true;
    };
    await inject(dev);
    runApp(
      ScreenUtilInit(
        designSize: const Size(390, 844),
        minTextAdapt: true,
        splitScreenMode: true,
        builder: (_, _) => BlocProvider(
          create: (_) => di<BasketCubit>(),
          child: const CloudApp(),
        ),
      ),
    );
  } catch (e) {
    runApp(
      MaterialApp(
        home: Scaffold(
          body: SafeArea(
            child: Center(
              child: Text(
                'Не удалось запустить Firebase. Проверьте окружение и конфигурацию Firebase.\n${e.runtimeType}',
              ),
            ),
          ),
        ),
      ),
    );
  }
}
