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
              Icon(
                _getIconBasedOnTitle(),
                size: 64,
                color: Colors.red,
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
                style: const TextStyle(
                  fontSize: 16,
                  color: Colors.black87,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 32),
              ElevatedButton(
                onPressed: () {
                  // Retry the splash flow
                  Navigator.of(context).pushReplacement(
                    MaterialPageRoute(builder: (_) => const SplashScreen()),
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red,
                  padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 12),
                ),
                child: const Text(
                  'Retry',
                  style: TextStyle(
                    fontSize: 16,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Color _getColorBasedOnTitle() {
  //   switch (title) {
  //     case "No Internet Connection":
  //       return Colors.orange;
  //     case "Network Error":
  //       return Colors.blue;
  //     case "Token Expired":
  //       return Colors.red;
  //     default:
  //       return Colors.grey;
  //   }
  // }

  IconData _getIconBasedOnTitle() {
    switch (title) {
      case "No Internet Connection":
        return Icons.wifi_off;
      case "Network Error":
        return Icons.signal_wifi_connected_no_internet_4;
      case "Token Expired":
        return Icons.error_outline;
      default:
        return Icons.error;
    }
  }
}