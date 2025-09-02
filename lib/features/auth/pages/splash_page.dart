// splash_screen.dart
import 'dart:convert';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:kmh_my_app/core/constants/app_constants.dart';
import 'package:kmh_my_app/features/auth/widgets/app_token_expired.dart';
import 'package:kmh_my_app/features/home/pages/home_page..dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:kmh_my_app/features/auth/pages/login.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, required Future<Widget> Function() onInitializationComplete});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _initializeApp();
  }

  // Method to validate app token against your API
  Future<bool> _validateAppTokenWithApi() async {
    try {
      const AppAuthToken = AppConstants.appAuthToken;
      
      // Make a test API call to validate the token
      final testApiUrl = Uri(
        scheme: "http",
        host: "111.93.118.27",
        port: 80,
        path: "KmhIApi/aircare/v1/consultant/schedule/v1",
        queryParameters: {
          "fdate": DateTime.now().toIso8601String(), // dummy date
          "tdate":  DateTime.now().toIso8601String(), // dummy date
          "locationid": "300300",
        },
      );
      
      final client = HttpClient();
      final request = await client.getUrl(testApiUrl);
      request.headers.add('AppAuthToken', AppAuthToken, preserveHeaderCase: true);
      
      final response = await request.close();
      
      // If API returns 401, the token is expired
      return response.statusCode != 401;
    } catch (e) {
      print('Error validating app token with API: $e');
      return false;
    }
    
  }

  Future<void> _initializeApp() async {
    // Add a small delay to show the splash screen
    await Future.delayed(const Duration(seconds: 2));
    
    if (!mounted) return;
    
    try {
      // First validate the app token with your API
      final isAppTokenValid = await _validateAppTokenWithApi();
      print("App token validation result: $isAppTokenValid");
      
      if (!isAppTokenValid) {
        // Token is expired, show token expired screen
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (context) => const TokenExpiredScreen(
              message: "Your application is outdated. For continued access, please contact your administrator to install the latest version.",
            ),
          ),
        );
        return;
      }
      
      // Token is valid, check user login status
      final prefs = await SharedPreferences.getInstance();
      final isLoggedIn = prefs.getBool('isLoggedIn') ?? false;
      Widget nextScreen;

      if (isLoggedIn) {
        final loginId = prefs.getString('loginId') ?? '';
        final loginDataStr = prefs.getString('loginData') ?? '{}';
        
        try {
          final loginData = jsonDecode(loginDataStr) as Map<String, dynamic>;
          nextScreen = HomePage(loginId: loginId, loginData: loginData);
        } catch (e) {
          nextScreen = const LoginPage();
        }
      } else {
        nextScreen = const LoginPage();
      }
      
      // Navigate to the appropriate screen
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (context) => nextScreen),
      );
    } catch (e) {
      if (!mounted) return;
      
      // If there's an error, show an error screen
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (context) => const TokenExpiredScreen(
            message: "Application initialization failed. Please try again.",
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: Image.asset(
          "assets/images/logo.png",
          width: MediaQuery.of(context).size.width * 0.55,
          height: MediaQuery.of(context).size.width * 0.55,
        ),
      ),
    );
  }
}