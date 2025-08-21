import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'pages/login.dart';
import 'pages/home_page.dart.dart';
import 'pages/splash_page.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized(); // Ensure binding is initialized
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp, // Lock to portrait mode, top of device up
  ]).then((_) {
    runApp(const MyApp());
  });
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  Future<Widget> checkLoginStatus() async {
    final prefs = await SharedPreferences.getInstance();
    final isLoggedIn = prefs.getBool('isLoggedIn') ?? false;

    if (isLoggedIn) {
      final loginId = prefs.getString('loginId') ?? '';
      final loginData =
          jsonDecode(prefs.getString('loginData') ?? '{}')
              as Map<String, dynamic>;

      return HomePage(loginId: loginId, loginData: loginData);
    } else {
      return const LoginPage();
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      color: Colors.deepPurple,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        // Apply Poppins to all text
        textTheme: GoogleFonts.poppinsTextTheme(),

        fontFamily: 'Poppins',
        appBarTheme: AppBarTheme(
         
          systemOverlayStyle: SystemUiOverlayStyle(
            statusBarColor: Colors.deepPurple,
            statusBarIconBrightness: Brightness.light,
            statusBarBrightness: Brightness.dark,
          ),
        ),
      ),
      home:
          //  GridDropdown()
          SplashScreen(onInitializationComplete: checkLoginStatus),
    );
  }
}
