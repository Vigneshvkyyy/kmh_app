// app_token_expired.dart
import 'package:flutter/material.dart';
import 'package:kmh_my_app/features/auth/pages/splash_page.dart';

class TokenExpiredScreen extends StatelessWidget {
  final String title;
  final String message;

  const TokenExpiredScreen({
    super.key,
    required this.title,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Bigger logo / icons
              SizedBox(
                height: 120,
                width: 120,
                child: _getIconBasedOnTitle(),
              ),

              const SizedBox(height: 24),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: Colors.red,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              Text(
                message,
                style: const TextStyle(fontSize: 16, color: Colors.black),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 32),

              // If you want retry button back, uncomment this
              /*
              ElevatedButton(
                onPressed: () {
                  Navigator.of(context).pushReplacement(
                    MaterialPageRoute(builder: (_) => const SplashScreen()),
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 32,
                    vertical: 12,
                  ),
                ),
                child: const Text(
                  'Retry',
                  style: TextStyle(fontSize: 16, color: Colors.white),
                ),
              ),
              */
            ],
          ),
        ),
      ),
    );
  }

  Widget _getIconBasedOnTitle() {
    switch (title) {
      case "No Internet Connection":
        return const Icon(Icons.wifi_off, color: Colors.red, size: 100);
      case "Network Error":
        return const Icon(
          Icons.signal_wifi_connected_no_internet_4,
          color: Colors.orange,
          size: 100,
        );
      case "Token Expired":
        return Image.asset(
          "assets/images/kmh_logo_kb.png",
          width: 100,
          height: 100,
        );
      default:
        return const Icon(Icons.error, color: Colors.grey, size: 100);
    }
  }
}
