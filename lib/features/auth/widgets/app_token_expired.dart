import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class TokenExpiredPage extends StatelessWidget {
  final String message;
  
  const TokenExpiredPage({
    super.key,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    // Block back button and physical back button on Android
    return WillPopScope(
      onWillPop: () async {
        // Prevent going back
        SystemChannels.platform.invokeMethod('SystemNavigator.pop');
        return false;
      },
      child: Scaffold(
        backgroundColor: Colors.white,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.error_outline,
                  size: 64,
                  color: Colors.red,
                ),
                const SizedBox(height: 24),
                Text(
                  "Token Expired",
                  style: TextStyle(
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                    color: Colors.red[700],
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  message,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 16,
                    color: Colors.black87,
                  ),
                ),
                const SizedBox(height: 32),
                ElevatedButton.icon(
                  onPressed: () {
                    // Optionally open email or phone
                    _contactITTeam();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.deepPurple,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                  ),
                  icon: const Icon(Icons.contact_support),
                  label: const Text("Contact IT Team"),
                ),
                const SizedBox(height: 16),
                TextButton(
                  onPressed: () {
                    // Close the app completely
                    SystemNavigator.pop();
                  },
                  child: const Text(
                    "Exit App",
                    style: TextStyle(color: Colors.grey),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
  
  void _contactITTeam() {
    // Implement contact functionality
    // This could open an email client, phone dialer, or other contact method
  }
}