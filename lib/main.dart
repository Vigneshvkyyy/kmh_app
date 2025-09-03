import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kmh_my_app/core/constants/app_constants.dart';
import 'package:kmh_my_app/features/auth/widgets/app_token_expired.dart';
import 'package:kmh_my_app/features/home/pages/home_page..dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'features/auth/pages/login.dart';
import 'features/auth/pages/splash_page.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  
  // Set preferred orientations
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]).then((_) {
    // Show splash screen immediately
    runApp(
      MaterialApp(
        home: SplashScreen(),
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          primaryColor: Colors.deepPurple,
          scaffoldBackgroundColor: Colors.white,
          textTheme: GoogleFonts.poppinsTextTheme(),
        ),
      ),
    );
  });
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  // Enhanced token validation with better error handling
  Future<bool> _validateAppToken() async {
    try {
      const AppAuthToken = AppConstants.appAuthToken;
      
      print("Validating app token: $AppAuthToken");
      
      // First, check if the token is empty or malformed
      if (AppAuthToken.isEmpty) {
        print("App token is empty");
        return false;
      }
      
      // Decode the token to check expiration
      final decoded = utf8.decode(base64.decode(AppAuthToken));
      final jsonData = json.decode(decoded);
      
      // Check if token is a list and get the first item
      if (jsonData is List && jsonData.isNotEmpty) {
        final tokenData = jsonData[0];
        final expiryDateStr = tokenData['ExpiryDate'];
        
        if (expiryDateStr != null) {
          // Parse the expiry date (format: "Sep 24 2025  2:47PM")
          final cleanedDateStr = expiryDateStr.replaceAll('  ', ' ');
          final dateFormat = DateFormat('MMM dd yyyy h:mma');
          final expiryDate = dateFormat.parse(cleanedDateStr);
          final now = DateTime.now();
          
          print("Token expiry date: $expiryDate");
          print("Current date: $now");
          print("Token is valid: ${now.isBefore(expiryDate)}");
          
          // FOR TESTING: Uncomment the line below to simulate expired token
          return false; // Force token to be expired for testing
          
          // return now.isBefore(expiryDate);
        } else {
          print("ExpiryDate is null in token data");
          return false;
        }
      } else {
        print("Token data is not a list or is empty");
        return false;
      }
    } catch (e) {
      print('Error validating app token: $e');
      return false;
    }
  }

  Future<Widget> checkLoginStatus() async {
    print("Starting app initialization...");
    
    // FIRST AND MOST IMPORTANT: Check if app token is valid
    final isAppTokenValid = await _validateAppToken();
    print("App token validation result: $isAppTokenValid");
    
    if (!isAppTokenValid) {
      print("App token is expired or invalid. Showing token expired screen.");
      return const TokenExpiredScreen(
        message: "The application token has expired. Please contact support to update the application.",
      );
    }

    print("App token is valid. Checking user login status...");
    
    // Only check user login status if app token is valid
    try {
      final prefs = await SharedPreferences.getInstance();
      final isLoggedIn = prefs.getBool('isLoggedIn') ?? false;

      if (isLoggedIn) {
        final loginId = prefs.getString('loginId') ?? '';
        final loginDataStr = prefs.getString('loginData') ?? '{}';
        
        // Check if login data is valid JSON
        try {
          final loginData = jsonDecode(loginDataStr) as Map<String, dynamic>;
          print("User is logged in. Navigating to HomePage.");
          return HomePage(loginId: loginId, loginData: loginData);
        } catch (e) {
          print('Error parsing login data: $e. Navigating to LoginPage.');
          return const LoginPage();
        }
      } else {
        print("User is not logged in. Navigating to LoginPage.");
        return const LoginPage();
      }
    } catch (e) {
      print('Error checking login status: $e. Navigating to LoginPage.');
      return const LoginPage();
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      color: Colors.deepPurple,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primaryColor: Colors.deepPurple,
        scaffoldBackgroundColor: Colors.white,
        textTheme: GoogleFonts.poppinsTextTheme(),
      ),
      home: FutureBuilder<Widget>(
        future: checkLoginStatus(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return SplashScreen();
          } else if (snapshot.hasData) {
            return snapshot.data!;
          } else {
            return const LoginPage();
          }
        },
      ),
    );
  }
}