// services/token_service.dart
import 'package:shared_preferences/shared_preferences.dart';

class TokenService {
  static const String _appTokenKey = 'app_auth_token';
  static const String _validAppToken = 'W3siTG9naW5JZCI6MSwiUm9sZXMiOiJTa3lSYW5nZXIiLCJDcmVhdGVkVGltZVN0YW1wIjoiSnVsIDI2IDIwMjUgIDI6NDdQTSIsIkV4cGlyeURhdGUiOiJTZXAgMjQgMjAyNSAgMjo0N1BNIiwiQXBwTmFtZSI6IlNreVJhbmdlciJ9XQ==';

  // Check if the stored app token is valid
  static Future<bool> isAppTokenValid() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final storedToken = prefs.getString(_appTokenKey);
      
      // If no token is stored, store the valid one and return true
      if (storedToken == null) {
        await prefs.setString(_appTokenKey, _validAppToken);
        return true;
      }
      
      // Compare with the known valid token
      return storedToken == _validAppToken;
    } catch (e) {
      return false;
    }
  }

  // Clear the stored token (for logout scenarios)
  static Future<void> clearAppToken() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_appTokenKey);
  }

  // Get the current app token
  static Future<String?> getAppToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_appTokenKey);
  }
}