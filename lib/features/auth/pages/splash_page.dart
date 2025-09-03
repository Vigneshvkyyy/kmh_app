// splash_screen.dart
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:kmh_my_app/features/home/pages/home_page..dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:kmh_my_app/core/constants/app_constants.dart';
import 'package:kmh_my_app/features/auth/pages/login.dart';
import 'package:kmh_my_app/features/auth/widgets/app_token_expired.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _opacityAnimation;
  late Animation<double> _scaleAnimation; // Added scale animation

  @override
  void initState() {
    super.initState();

    // Animation controller
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );

    // Fade in animation
    _opacityAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeIn),
    );

    // Scale animation - starts small and grows to normal size
    _scaleAnimation = Tween<double>(begin: 0.8, end: 1.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeOutBack),
    );

    // Start animation
    _controller.forward();

    // Start splash flow after animation begins
    _startSplashFlow();
  }

  Future<void> _startSplashFlow() async {
    // Wait for animation to complete
    await Future.delayed(const Duration(milliseconds: 2000));

    // Then run token + login logic
    final nextScreen = await _initializeAppLogic();

    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => nextScreen),
    );
  }

  /// ✅ Validate app token with API
  Future<bool> _validateAppTokenWithApi() async {
    try {
      const AppAuthToken = AppConstants.appAuthToken;

      final testApiUrl = Uri(
        scheme: "http",
        host: "111.93.118.27",
        port: 80,
        path: "KmhIApi/aircare/v1/consultant/schedule/v1",
        queryParameters: {
          "fdate": DateTime.now().toIso8601String(),
          "tdate": DateTime.now().toIso8601String(),
          "locationid": "300300",
        },
      );

      final client = HttpClient();
      final request = await client.getUrl(testApiUrl);
      request.headers.add('AppAuthToken', AppAuthToken, preserveHeaderCase: true);

      final response = await request.close();
      return response.statusCode != 401;
    } catch (e) {
      debugPrint('Error validating app token with API: $e');
      return false;
    }
  }

  /// ✅ Decide next screen after token + login check
  Future<Widget> _initializeAppLogic() async {
    try {
      final isAppTokenValid = await _validateAppTokenWithApi();

      if (!isAppTokenValid) {
        return const TokenExpiredScreen(
          message:
              "Your application is outdated. Please contact your administrator.",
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
        message: "Application initialization failed. Please try again.",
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
    return Scaffold(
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
            "assets/images/logo.png",
            width: MediaQuery.of(context).size.width * 0.99,
            height: MediaQuery.of(context).size.width * 0.99,
          ),
        ),
      ),
    );
  }
}