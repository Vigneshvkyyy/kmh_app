import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'features/auth/pages/splash_page.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // await clearCacheOnVersionChange();

  SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]).then((
    _,
  ) {
    // Global status/navigation bar style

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

//adb pair 192.168.137.140:41551
//adb connect 192.168.137.140:5555
//adb tcpip 5555
//adb devicesadb tcpip 5555
//adb connect 192.168.137.185:5555
//adb connect 192.168.137.26:5555
//flutter build apk --target-platform android-arm64

// Future<void> clearCacheOnVersionChange() async {
//   final prefs = await SharedPreferences.getInstance();
//   final info = await PackageInfo.fromPlatform();

//   String? savedVersion = prefs.getString('app_version');
//   String currentVersion = info.version;

//   if (savedVersion == null || savedVersion != currentVersion) {
//     // Clear all data
//     await prefs.clear();

//     // Save new version
//     await prefs.setString('app_version', currentVersion);
//   }
// }
