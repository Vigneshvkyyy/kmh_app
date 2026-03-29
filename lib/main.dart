import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:kmh_my_app/features/home/widgets/opdp_3.dart';
import 'features/auth/pages/splash_page.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();  
  
  
   SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]).then((
    _,                           
  ) {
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
      home: const SplashScreen(),
    );

  }
}
//adb pair 192.168.137.190:5555  
//adb tcpip 5555
//adb devices
//adb connect 192.168.137.191:5555  
//adb connect 192.168.137.190:5555                                      
//flutter build apk --target-platform android-arm64
