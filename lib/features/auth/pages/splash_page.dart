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

class _SplashScreenState extends State<SplashScreen> {
  bool _hasNavigated = false;
  late Timer _timeoutTimer;

@override
void initState() {
  super.initState();

  _timeoutTimer = Timer(const Duration(seconds: 3), () {
    if (!_hasNavigated && mounted) {
      debugPrint('Splash screen timeout - forcing navigation');
      _forceNavigationToFallback();
    }
  });

  // ✅ Allow at least one frame to render before navigating
  WidgetsBinding.instance.addPostFrameCallback((_) async {
    await Future.delayed(const Duration(milliseconds: 1500)); // 👈 Wait 0.8 sec for animation
    _initializeAndNavigate();
  });
}


  /// Quick internet connection check with reduced timeout
  Future<bool> _hasInternetConnection() async {
    try {
      final connectivityResult = await Connectivity().checkConnectivity();
      if (connectivityResult == ConnectivityResult.none) return false;

      // Reduced timeout for quicker failure
      final result = await InternetAddress.lookup('google.com')
          .timeout(const Duration(milliseconds: 800));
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
      request.headers.add('AppAuthToken', AppAuthToken, preserveHeaderCase: true);

      final response = await request.close();
      return response.statusCode != 401;
    } catch (e) {
      debugPrint('API validation failed: $e');
      return null;
    }
  }

  /// ✅ IMPROVED: Check if user is logged in with proper validation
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
            'loginData': loginData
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

  /// ✅ FIXED: Simplified and optimized navigation logic
  Future<void> _initializeAndNavigate() async {
    if (_hasNavigated) return;

    try {
      // 1️⃣ FIRST: Check login status (FAST - local storage)
      final loginStatus = await _checkUserLoginStatus();
      
      // 2️⃣ SECOND: If user is NOT logged in, skip token validation and go directly to login
      if (loginStatus['isLoggedIn'] != true) {
        debugPrint('User not logged in - navigating directly to login');
        if (!mounted || _hasNavigated) return;
        
        _hasNavigated = true;
        _timeoutTimer.cancel();
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const LoginPage()),
        );
        return;
      }

      // 3️⃣ THIRD: User IS logged in, now check token validity
      
      // First try LOCAL validation (FAST - no network)
      debugPrint('User logged in - validating token locally first');
      final localTokenValid = _validateAppTokenLocally();
      
      if (localTokenValid) {
        debugPrint('Local token validation PASSED - proceeding to home');
        if (!mounted || _hasNavigated) return;
        await _navigateBasedOnLoginStatus(loginStatus);
        return;
      }

      debugPrint('Local token validation FAILED - checking internet for API validation');
      
      // Local validation failed, check internet for API validation
      final hasInternet = await _hasInternetConnection();

      if (!hasInternet) {
        debugPrint('No internet - cannot validate expired token');
        _navigateToErrorScreen(
          title: _getErrorTitle(false, hasInternet),
          message: _getErrorMessage(false, hasInternet),
        );
        return;
      }

      // 4️⃣ FOURTH: Validate token via API (only when local validation fails)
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

      // 5️⃣ FINALLY: All validations passed, navigate to home
      debugPrint('API token validation PASSED - proceeding to home');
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

  /// Navigate based on login status with PIN check
  Future<void> _navigateBasedOnLoginStatus(Map<String, dynamic> loginStatus) async {
    if (!mounted || _hasNavigated) return;
    
    _hasNavigated = true;
    _timeoutTimer.cancel();

    // Quick PIN check
    final pinStatus = await _checkPinStatus();
    
    if (pinStatus['isPinSet'] == true && pinStatus['isPinEnabled'] == true) {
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
  }

  /// Fallback navigation when timeout occurs
  void _forceNavigationToFallback() {
    if (_hasNavigated) return;
    
    _hasNavigated = true;
    _timeoutTimer.cancel();

    // Try to get login status quickly for fallback
    SharedPreferences.getInstance().then((prefs) {
      final isLoggedIn = prefs.getBool('isLoggedIn') ?? false;
      
      if (isLoggedIn && mounted) {
        final loginId = prefs.getString('loginId') ?? '';
        final loginDataStr = prefs.getString('loginData') ?? '{}';
        
        if (loginId.isNotEmpty && loginDataStr != '{}') {
          try {
            final loginData = jsonDecode(loginDataStr) as Map<String, dynamic>;
            
            Navigator.of(context).pushReplacement(
              MaterialPageRoute(
                builder: (_) => HomePage(
                  loginId: loginId,
                  loginData: loginData,
                ),
              ),
            );
            return;
          } catch (_) {
            // Fall through to login page if data is corrupted
          }
        }
      }
      
      // Ultimate fallback - go to login page
      if (mounted) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const LoginPage()),
        );
      }
    }).catchError((_) {
      // Ultimate fallback - just go to login
      if (mounted) {
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(builder: (_) => const LoginPage()),
        );
      }
    });
  }

  void _navigateToErrorScreen({required String title, required String message}) {
    if (!mounted || _hasNavigated) return;

    _hasNavigated = true;
    _timeoutTimer.cancel();
    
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
    _timeoutTimer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: TweenAnimationBuilder<double>(
          duration: const Duration(milliseconds: 1500),
          tween: Tween<double>(begin: 0.0, end: 1.0),
          curve: Curves.easeInOut,
          builder: (context, value, child) {
            return Opacity(
              opacity: value,
              child: Transform.scale(
                scale: 0.8 + (value * 0.2),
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