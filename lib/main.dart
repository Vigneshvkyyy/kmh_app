import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'pages/home_page.dart.dart';
import 'pages/login.dart';
import 'pages/splash_page.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  // Lock to portrait
  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]).then((
    _,
  ) {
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
    SystemUiOverlayStyle(
      statusBarColor: Colors.deepPurple, // status bar color
      statusBarIconBrightness: Brightness.light, // white icons
    );
    return MaterialApp(
      color: Colors.deepPurple,
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primaryColor: Colors.deepPurple,
        scaffoldBackgroundColor: Colors.white,
        textTheme: GoogleFonts.poppinsTextTheme(),

        // ✅ Force status bar deep purple on every screen
      ),
      home: SplashScreen(onInitializationComplete: checkLoginStatus),
    );
  }
}
