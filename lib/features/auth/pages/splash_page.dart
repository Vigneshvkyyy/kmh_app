// ignore_for_file: unused_element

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
  bool _hasNavigated = false;
  late Timer _timeoutTimer;
  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();

    // Initialize animation controller
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 2000),
      vsync: this,
    );

    // Setup fade animation
    _fadeAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: const Interval(0.0, 0.6, curve: Curves.easeInOut),
      ),
    );

    // Setup scale animation
    _scaleAnimation = Tween<double>(begin: 0.5, end: 1.0).animate(
      CurvedAnimation(
        parent: _animationController,
        curve: const Interval(0.2, 1.0, curve: Curves.elasticOut),
      ),
    );

    // Start animation
    _animationController.forward();

    // Set a hard timeout of 4 seconds maximum
    _timeoutTimer = Timer(const Duration(seconds: 4), () {
      if (!_hasNavigated && mounted) {
        debugPrint('Splash screen timeout - forcing navigation');
        _forceNavigationToFallback();
      }
    });

    // Start navigation after ensuring animation completes
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _initializeAndNavigate();
    });
  }

  /// Quick internet connection check with reduced timeout
  Future<bool> _hasInternetConnection() async {
    try {
      final connectivityResult = await Connectivity().checkConnectivity();
      if (connectivityResult == ConnectivityResult.none) return false;

      // Reduced timeout for quicker failure
      final result = await InternetAddress.lookup(
        'google.com',
      ).timeout(const Duration(milliseconds: 800));
      return result.isNotEmpty && result[0].rawAddress.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  /// ✅ Validate AppToken locally (FAST - no network call)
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

  /// Fast token validation with shorter timeout (ONLY when needed)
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
        ..connectionTimeout = const Duration(seconds: 1);

      final request = await client.getUrl(testApiUrl);
      request.headers.add(
        'AppAuthToken',
        AppAuthToken,
        preserveHeaderCase: true,
      );

      final response = await request.close();
      return response.statusCode != 401;
    } catch (e) {
      debugPrint('API validation failed: $e');
      return null;
    }
  }

  /// ✅ FIXED: Improved login status check with better validation
  Future<Map<String, dynamic>> _checkUserLoginStatus() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final isLoggedIn = prefs.getBool('isLoggedIn') ?? false;

      debugPrint('Login status from SharedPreferences: $isLoggedIn');

      if (isLoggedIn) {
        final loginId = prefs.getString('loginId') ?? '';
        final loginDataStr = prefs.getString('loginData') ?? '{}';

        // Validate that we have actual login data
        if (loginId.isEmpty || loginDataStr == '{}') {
          debugPrint('Invalid login data - forcing logout');
          await prefs.setBool('isLoggedIn', false);
          await prefs.remove('loginId');
          await prefs.remove('loginData');
          return {'isLoggedIn': false};
        }

        try {
          final loginData = jsonDecode(loginDataStr) as Map<String, dynamic>;

          if (loginData.isEmpty) {
            debugPrint('Incomplete login data - forcing logout');
            await prefs.setBool('isLoggedIn', false);
            return {'isLoggedIn': false};
          }

          debugPrint('User is logged in with ID: $loginId');
          return {
            'isLoggedIn': true,
            'loginId': loginId,
            'loginData': loginData,
          };
        } catch (e) {
          debugPrint('Error parsing login data: $e');
          await prefs.setBool('isLoggedIn', false);
          await prefs.remove('loginData');
          return {'isLoggedIn': false};
        }
      } else {
        debugPrint('User is not logged in');
        return {'isLoggedIn': false};
      }
    } catch (e) {
      debugPrint('Error checking login status: $e');
      return {'isLoggedIn': false};
    }
  }

  /// Get appropriate error message
  String _getErrorMessage(bool? apiResult, bool hasInternet) {
    if (!hasInternet) {
      return "No internet connection. Please check your network and try again.";
    }

    if (apiResult == null) {
      return "Network error during validation. Please try again.";
    }

    if (!apiResult) {
      return "Application token has expired. Please contact support.";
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

  /// Fast PIN check
  Future<Map<String, bool>> _checkPinStatus() async {
    try {
      final isPinSet = await PinService.isPinSet();
      final isPinEnabled = await PinService.isPinEnabled();
      return {'isPinSet': isPinSet, 'isPinEnabled': isPinEnabled};
    } catch (_) {
      return {'isPinSet': false, 'isPinEnabled': false};
    }
  }

  /// ✅ FIXED: Optimized and corrected navigation logic with animation completion check
  Future<void> _initializeAndNavigate() async {
    if (_hasNavigated) return;

    try {
      // Wait for animation to complete (2 seconds) before proceeding
      await Future.delayed(const Duration(milliseconds: 2000));

      if (_hasNavigated) return;

      // 1️⃣ FIRST: Check login status (FAST - local storage)
      final loginStatus = await _checkUserLoginStatus();
      final bool isUserLoggedIn = loginStatus['isLoggedIn'] == true;

      debugPrint('User login status: $isUserLoggedIn');

      // 2️⃣ SECOND: If user is NOT logged in, skip token validation and go directly to login
      if (!isUserLoggedIn) {
        debugPrint('User not logged in - navigating directly to login');
        if (!mounted || _hasNavigated) return;

        _hasNavigated = true;
        _timeoutTimer.cancel();
        _navigateWithAnimation(const LoginPage());
        return;
      }

      // 3️⃣ THIRD: User IS logged in, now proceed with navigation
      debugPrint('User is logged in - proceeding to home/PIN page');

      if (!mounted || _hasNavigated) return;

      await _navigateBasedOnLoginStatus(loginStatus);
    } on TimeoutException {
      debugPrint('Navigation timed out - using fallback');
      if (!_hasNavigated && mounted) {
        _forceNavigationToFallback();
      }
    } catch (e) {
      debugPrint('Navigation error: $e');
      if (!_hasNavigated && mounted) {
        _forceNavigationToFallback();
      }
    }
  }

  /// Navigate with fade transition
  void _navigateWithAnimation(Widget page) {
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) => page,
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          const begin = Offset(1.0, 0.0);
          const end = Offset.zero;
          const curve = Curves.easeInOut;

          var tween = Tween(
            begin: begin,
            end: end,
          ).chain(CurveTween(curve: curve));
          var offsetAnimation = animation.drive(tween);

          return SlideTransition(
            position: offsetAnimation,
            child: FadeTransition(opacity: animation, child: child),
          );
        },
        transitionDuration: const Duration(milliseconds: 500),
      ),
    );
  }

  /// Navigate based on login status with PIN check
  Future<void> _navigateBasedOnLoginStatus(
    Map<String, dynamic> loginStatus,
  ) async {
    if (!mounted || _hasNavigated) return;

    _hasNavigated = true;
    _timeoutTimer.cancel();

    // Quick PIN check
    final pinStatus = await _checkPinStatus();

    if (pinStatus['isPinSet'] == true && pinStatus['isPinEnabled'] == true) {
      _navigateWithAnimation(
        EnterPinPage(
          loginId: loginStatus['loginId'] as String,
          loginData: loginStatus['loginData'] as Map<String, dynamic>,
        ),
      );
    } else {
      _navigateWithAnimation(
        HomePage(
          loginId: loginStatus['loginId'] as String,
          loginData: loginStatus['loginData'] as Map<String, dynamic>,
        ),
      );
    }
  }

  /// Fallback navigation when timeout occurs
  void _forceNavigationToFallback() {
    if (_hasNavigated) return;

    _hasNavigated = true;
    _timeoutTimer.cancel();

    // Try to get login status quickly for fallback
    SharedPreferences.getInstance()
        .then((prefs) {
          final isLoggedIn = prefs.getBool('isLoggedIn') ?? false;

          if (isLoggedIn && mounted) {
            final loginId = prefs.getString('loginId') ?? '';
            final loginDataStr = prefs.getString('loginData') ?? '{}';

            if (loginId.isNotEmpty && loginDataStr != '{}') {
              try {
                final loginData =
                    jsonDecode(loginDataStr) as Map<String, dynamic>;

                _navigateWithAnimation(
                  HomePage(loginId: loginId, loginData: loginData),
                );
                return;
              } catch (_) {
                // Fall through to login page if data is corrupted
              }
            }
          }

          // Ultimate fallback - go to login page
          if (mounted) {
            _navigateWithAnimation(const LoginPage());
          }
        })
        .catchError((_) {
          // Ultimate fallback - just go to login
          if (mounted) {
            _navigateWithAnimation(const LoginPage());
          }
        });
  }

  void _navigateToErrorScreen({
    required String title,
    required String message,
  }) {
    if (!mounted || _hasNavigated) return;

    _hasNavigated = true;
    _timeoutTimer.cancel();

    _navigateWithAnimation(TokenExpiredScreen(title: title, message: message));
  }

  @override
  void dispose() {
    _animationController.dispose();
    _timeoutTimer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: AnimatedBuilder(
          animation: _animationController,
          builder: (context, child) {
            return Opacity(
              opacity: _fadeAnimation.value,
              child: Transform.scale(
                scale: _scaleAnimation.value,
                child: child,
              ),
            );
          },
          child: Image.asset(
            "assets/images/kmh_logo_kb.png",
            width: MediaQuery.of(context).size.width * 0.6,
            height: MediaQuery.of(context).size.height * 0.6,
            fit: BoxFit.contain,
          ),
        ),
      ),
    );
  }
}
