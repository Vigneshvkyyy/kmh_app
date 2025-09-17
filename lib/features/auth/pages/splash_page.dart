// splash_page.dart
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:kmh_my_app/core/constants/app_constants.dart';
import 'package:kmh_my_app/features/auth/pages/login.dart';
import 'package:kmh_my_app/features/auth/widgets/app_token_expired.dart';
import 'package:kmh_my_app/features/auth/pages/no_internet_screen.dart';
import 'package:kmh_my_app/features/home/pages/home_page..dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _opacityAnimation;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration:  Duration(seconds: 3), // 4s animation
    );

    // ✅ Fade in slowly across the whole duration
    _opacityAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: const Interval(0.0, 1.0, curve: Curves.easeInOut),
      ),
    );

    // ✅ Scale: Big (1.5x) → Small (0.7x) → Bounce back to 1.0
    _scaleAnimation = TweenSequence<double>([
      TweenSequenceItem(
        tween: Tween<double>(begin: 1.5, end: 0.7)
            .chain(CurveTween(curve: Curves.easeInOut)),
        weight: 50,
      ),
      TweenSequenceItem(
        tween: Tween<double>(begin: 0.7, end: 1.0)
            .chain(CurveTween(curve: Curves.elasticOut)),
        weight: 50,
      ),
    ]).animate(_controller);

    _controller.forward();

    _startSplashFlow();
  }

  Future<void> _startSplashFlow() async {
    await Future.delayed(const Duration(seconds: 3));
    final nextScreen = await _initializeAppLogic();

    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => nextScreen),
    );
  }

  Future<bool?> _validateAppTokenWithApi() async {
    try {
      const AppAuthToken = AppConstants.appAuthToken;

      final testApiUrl = Uri(
        scheme: "http",
        host: "111.93.118.27",
        port: 80,
        path: "KmhInternalsApi/aircare/v1/consultant/schedule/v1",
        queryParameters: {
          "fdate": DateTime.now().toIso8601String(),
          "tdate": DateTime.now().toIso8601String(),
          "locationid": "300300",
        },
      );

      final client = HttpClient()
        ..connectionTimeout = const Duration(seconds: 5);

      final request = await client.getUrl(testApiUrl);
      request.headers.add('AppAuthToken', AppAuthToken, preserveHeaderCase: true);

      final response = await request.close();
      return response.statusCode != 401;
    } catch (e) {
      debugPrint('⚠️ API validation failed: $e');
      return null;
    }
  }

  bool _validateAppTokenLocally() {
    try {
      const AppAuthToken = AppConstants.appAuthToken;

      if (AppAuthToken.isEmpty) return false;

      final decoded = utf8.decode(base64.decode(AppAuthToken));
      final jsonData = json.decode(decoded);

      if (jsonData is List && jsonData.isNotEmpty) {
        final tokenData = jsonData[0];
        final expiryDateStr = tokenData['ExpiryDate'];

        if (expiryDateStr != null) {
          final cleanedDateStr = expiryDateStr.replaceAll('  ', ' ');
          final dateFormat = DateFormat('MMM dd yyyy h:mma');
          final expiryDate = dateFormat.parse(cleanedDateStr);
          final now = DateTime.now();

          return now.isBefore(expiryDate);
        }
      }
      return false;
    } catch (e) {
      debugPrint('⚠️ Local token validation failed: $e');
      return false;
    }
  }

  Future<Widget> _initializeAppLogic() async {
    try {
      bool isAppTokenValid = false;

      final apiResult = await _validateAppTokenWithApi();

      if (apiResult == null) {
        final localValid = _validateAppTokenLocally();

        if (localValid) {
          return NoInternetScreen(
            onRetry: () {
              if (!mounted) return;
              Navigator.of(context).pushReplacement(
                MaterialPageRoute(builder: (_) => const SplashScreen()),
              );
            },
          );
        } else {
          return const TokenExpiredScreen(
            message: "Your application token has expired. Please contact support.",
          );
        }
      } else {
        isAppTokenValid = apiResult;
      }

      if (!isAppTokenValid) {
        return const TokenExpiredScreen(
          message: "Your application is outdated. For continued access, please contact your administrator to install the latest version.",
        );
      }

      final prefs = await SharedPreferences.getInstance();
      final isLoggedIn = prefs.getBool('isLoggedIn') ?? false;

      if (isLoggedIn) {
        final loginId = prefs.getString('loginId') ?? '';
        final loginDataStr = prefs.getString('loginData') ?? '{}';

        try {
          final loginData = jsonDecode(loginDataStr) as Map<String, dynamic>;
          return HomePage(loginId: loginId, loginData: loginData);
        } catch (_) {
          return const LoginPage();
        }
      } else {
        return const LoginPage();
      }
    } catch (e) {
      return const TokenExpiredScreen(
        message: "App initialization failed. Please try again.",
      );
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

 @override
Widget build(BuildContext context) {
  return AnnotatedRegion<SystemUiOverlayStyle>(
    value: const SystemUiOverlayStyle(
      statusBarColor: Colors.deepPurple, // Status bar color
      statusBarIconBrightness: Brightness.light, // Light icons
      systemNavigationBarColor: Colors.deepPurple, // Navigation bar color
      systemNavigationBarIconBrightness: Brightness.light,
    ),
    child: Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, child) {
            return Opacity(
              opacity: _opacityAnimation.value,
              child: Transform.scale(
                scale: _scaleAnimation.value,
                child: child,
              ),
            );
          },
          child: Image.asset(
            "assets/images/kmh_logo_kb.png",
            width: MediaQuery.of(context).size.width,
            height: MediaQuery.of(context).size.height,
          ),
        ),
      ),
    ),
  );
}

}
