import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:kmh_my_app/features/auth/widgets/entry_pin_page.dart';
import 'package:kmh_my_app/features/auth/widgets/pin_service.dart';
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

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _opacityAnimation;
  late Animation<double> _scaleAnimation;

  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;
  bool _hasNavigated = false;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    );

    _opacityAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _controller,
        curve: Curves.easeInOut,
      ),
    );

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

    // 🚀 Start animation
    _controller.forward();

    // 🚀 Start navigation immediately (don’t wait for animation)
    _initializeAndNavigate();
  }

  /// Check internet connection
  Future<bool> _hasInternetConnection() async {
    try {
      final connectivityResult = await Connectivity().checkConnectivity();
      if (connectivityResult == ConnectivityResult.none) return false;

      try {
        final result = await InternetAddress.lookup('example.com')
            .timeout(const Duration(seconds: 1));
        return result.isNotEmpty && result[0].rawAddress.isNotEmpty;
      } catch (_) {
        return false;
      }
    } catch (e) {
      debugPrint('Internet check error: $e');
      return false;
    }
  }

  /// Validate AppToken locally
  // ignore: unused_element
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
          return DateTime.now().isBefore(expiryDate);
        }
      }
      return false;
    } catch (e) {
      debugPrint('Local token validation failed: $e');
      return false;
    }
  }

  /// Validate AppToken via API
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

      final client = HttpClient()..connectionTimeout = const Duration(seconds: 2);
      final request = await client.getUrl(testApiUrl);
      request.headers.add('AppAuthToken', AppAuthToken, preserveHeaderCase: true);

      final response = await request.close();
      return response.statusCode != 401;
    } catch (e) {
      debugPrint('API validation failed: $e');
      return null; // null = network error
    }
  }

  /// Check if user is logged in
  Future<Map<String, dynamic>> _checkUserLoginStatus() async {
    final prefs = await SharedPreferences.getInstance();
    final isLoggedIn = prefs.getBool('isLoggedIn') ?? false;

    if (isLoggedIn) {
      final loginId = prefs.getString('loginId') ?? '';
      final loginDataStr = prefs.getString('loginData') ?? '{}';
      try {
        final loginData = jsonDecode(loginDataStr) as Map<String, dynamic>;
        return {'isLoggedIn': true, 'loginId': loginId, 'loginData': loginData};
      } catch (_) {
        return {'isLoggedIn': false};
      }
    } else {
      return {'isLoggedIn': false};
    }
  }

  /// Get appropriate error message based on validation result
  String _getErrorMessage(bool? apiResult, bool hasInternet) {
    if (!hasInternet) {
      return "No internet connection. Please check your network and try again.";
    }

    if (apiResult == null) {
      return "Network error during validation. Please try again.";
    }

    if (!apiResult) {
      return "Your application is outdated. For continued access, please contact your administrator to install the latest version. ";
    }

    return "An unexpected error occurred. Please try again.";
  }

  /// Get appropriate title based on error type
  String _getErrorTitle(bool? apiResult, bool hasInternet) {
    if (!hasInternet) {
      return "No Internet Connection";
    }

    if (apiResult == null) {
      return "Network Error";
    }

    if (!apiResult) {
      return "Token Expired";
    }

    return "Error";
  }

  /// Main navigation logic
  Future<void> _initializeAndNavigate() async {
    if (_hasNavigated) return;

    // 1️⃣ FIRST PRIORITY: Check internet connection
    final hasInternet = await _hasInternetConnection();

    if (!hasInternet) {
      debugPrint('No internet connection detected');
      _navigateToErrorScreen(
        title: _getErrorTitle(false, hasInternet),
        message: _getErrorMessage(false, hasInternet),
      );
      return;
    }

    // 2️⃣ SECOND PRIORITY: Validate token via API
    debugPrint('Internet available - validating token via API');
    final apiResult = await _validateAppTokenWithApi();

    if (apiResult == null) {
      debugPrint('API validation failed due to network error');
      _navigateToErrorScreen(
        title: _getErrorTitle(null, hasInternet),
        message: _getErrorMessage(null, hasInternet),
      );
      return;
    }

    if (!apiResult) {
      debugPrint('Token validation failed via API');
      _navigateToErrorScreen(
        title: _getErrorTitle(apiResult, hasInternet),
        message: _getErrorMessage(apiResult, hasInternet),
      );
      return;
    }

    // 3️⃣ Token is valid, check login status
    final loginStatus = await _checkUserLoginStatus();

    if (!mounted || _hasNavigated) return;
    _hasNavigated = true;

    if (loginStatus['isLoggedIn'] == true) {
      final isPinSet = await PinService.isPinSet();
      final isPinEnabled = await PinService.isPinEnabled();

      if (isPinSet && isPinEnabled) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => EnterPinPage(
              loginId: loginStatus['loginId'] as String,
              loginData: loginStatus['loginData'] as Map<String, dynamic>,
            ),
          ),
        );
      } else {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => HomePage(
              loginId: loginStatus['loginId'] as String,
              loginData: loginStatus['loginData'] as Map<String, dynamic>,
            ),
          ),
        );
      }
    } else {
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const LoginPage()),
      );
    }
  }

  void _navigateToErrorScreen({required String title, required String message}) {
    if (!mounted || _hasNavigated) return;

    _hasNavigated = true;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => TokenExpiredScreen(
          title: title,
          message: message,
        ),
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    _connectivitySubscription?.cancel();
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
            "assets/images/kmh_logo_kb.png",
            width: MediaQuery.of(context).size.width,
            height: MediaQuery.of(context).size.height,
          ),
        ),
      ),
    );
  }
}
