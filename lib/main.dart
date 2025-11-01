import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
// import 'package:kmh_my_app/features/home/widgets/billed_page.dart';

import 'features/auth/pages/splash_page.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();

  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]).then((
    _,
  ) {
    // Global status/navigation bar style
    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.deepPurple,

        statusBarIconBrightness: Brightness.light,
        systemNavigationBarColor: Colors.deepPurple,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
    );
    // app starts here
    runApp(const MyApp());
  });
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        primaryColor: Colors.deepPurple, //purple theme
        scaffoldBackgroundColor: Colors.white,
        textTheme: GoogleFonts.poppinsTextTheme(),
      ),
      home: const SplashScreen(), //splace screen
      //  BilledPage()
    );
  }
}

// flutter build apk --target-platform android-arm64
//adb pair 192.168.137.140:41551
//adb connect 192.168.137.140:5555
//adb tcpip 5555
//adb devices
//adb connect 192.168.137.140:5555
