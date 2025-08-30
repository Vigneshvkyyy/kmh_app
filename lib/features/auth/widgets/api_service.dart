// lib/services/api_service.dart
import 'dart:async';
import 'dart:convert';
import 'dart:io';

class TokenExpiredException implements Exception {
  final String message;
  TokenExpiredException([this.message = 'Expired Application Token!']);
  @override
  String toString() => message;
}

class ApiService {
  ApiService._();
  static final ApiService instance = ApiService._();

  final Duration connectTimeout = const Duration(seconds: 10);
  final Duration readTimeout = const Duration(seconds: 15);

  /// Generic GET that returns dynamic (Map or List)
  Future<dynamic> getJson(Uri uri, {Map<String, String>? headers}) async {
    final client = HttpClient()..connectionTimeout = connectTimeout;

    try {
      final request = await client.getUrl(uri);

      request.headers.set(HttpHeaders.contentTypeHeader, 'application/json');
      headers?.forEach(request.headers.set);

      final response = await request.close().timeout(readTimeout);
      final responseBody = await response.transform(utf8.decoder).join();
      final jsonData = json.decode(responseBody);

      if (response.statusCode == 401 ||
          (jsonData is Map &&
              jsonData['Message'] == 'Expired Application Token!')) {
        throw TokenExpiredException();
      }

      if (response.statusCode == 200) {
        return jsonData;
      }

      throw HttpException('Server error. Status: Re-Login..', uri: uri);
    } on SocketException {
      throw const SocketException('No Internet connection');
    } on TimeoutException {
      throw TimeoutException('Request timed out');
    } finally {
      client.close(force: true);
    }
  }
}
