import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kmh_my_app/core/constants/logger_service.dart';

import 'features/auth/pages/splash_page.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]).then((_) {
    // Global status/navigation bar style
    SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
      statusBarColor: Colors.deepPurple,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: Colors.deepPurple,
      systemNavigationBarIconBrightness: Brightness.light,
    ));

    // Initialize logging when app starts
    _initializeLogging();
    
    runApp(const MyApp());
  });
}

void _initializeLogging() {
  // Log app startup
  LoggerService().logAppOpen();
  
  // Add error logging for uncaught errors
  FlutterError.onError = (FlutterErrorDetails details) {
    LoggerService().logError(
      'Flutter Error: ${details.exception}',
      stackTrace: details.stack,
    );
    // Forward to original handler
    FlutterError.presentError(details);
  };

  // Platform channel errors
  PlatformDispatcher.instance.onError = (error, stack) {
    LoggerService().logError(
      'Platform Error: $error',
      stackTrace: stack,
    );
    return true;
  };
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primaryColor: Colors.deepPurple,
        scaffoldBackgroundColor: Colors.white,
        textTheme: GoogleFonts.poppinsTextTheme(),
      ),
      home: const SplashScreen(),
    );
  }
}
// flutter build apk --target-platform=android-arm64