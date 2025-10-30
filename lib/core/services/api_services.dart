import 'dart:async';
import 'dart:convert';
import 'dart:io';
import '../constants/app_constants.dart';
// This class would contain methods to interact with the API using the endpoints defined in ApiEndpoints.

class ApiService {
  final Duration timeout;

  ApiService({this.timeout = const Duration(seconds: 30)});

  /// GET request
  Future<dynamic> get(
    String endpoint, {
    Map<String, String>? queryParams,
    Map<String, String>? headers,
  }) async {
    Uri uri = Uri.parse(
      '${ApiBaseUrl.bseURL}$endpoint',
    ).replace(queryParameters: queryParams);
    uri = Uri(
      scheme: ApiUriConstants.scheme,
      host: ApiUriConstants.host,
      port: ApiUriConstants.port,
      path: "${ApiBaseUrl.bseURL}$endpoint",
      queryParameters: queryParams,
    );

    final client = HttpClient();
    try {
      final request = await client.getUrl(uri).timeout(timeout);
      _applyHeaders(request, headers);

      final response = await request.close().timeout(timeout);
      return await _handleResponse(response);
    } catch (e) {
      throw e.toString();
    } finally {
      client.close();
    }
  }

  /// POST request
  Future<dynamic> post(
    String endpoint,
    dynamic data, {
    Map<String, String>? queryParams,
    Map<String, String>? headers,
  }) async {
    Uri uri = Uri.parse(
      '${ApiBaseUrl.bseURL}$endpoint',
    ).replace(queryParameters: queryParams);
    uri = Uri(
      scheme: ApiUriConstants.scheme,
      host: ApiUriConstants.host,
      port: ApiUriConstants.port,
      path: "${ApiBaseUrl.bseURL}$endpoint",
      queryParameters: queryParams,
    );

    final client = HttpClient();
    try {
      final request = await client.postUrl(uri).timeout(timeout);
      _applyHeaders(request, headers);
      request.headers.contentType = ContentType.json;
      request.write(jsonEncode(data));

      final response = await request.close().timeout(timeout);
      return await _handleResponse(response);
    } catch (e) {
      throw (e.toString());
    } finally {
      client.close();
    }
  }

  /// Apply headers to request
  void _applyHeaders(HttpClientRequest request, Map<String, String>? headers) {
    final defaultHeaders = {
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    final merged = {...defaultHeaders, if (headers != null) ...headers};
    merged.forEach(
      (key, value) => request.headers.set(key, value, preserveHeaderCase: true),
    );
  }

  /// Handle response
  Future<dynamic> _handleResponse(HttpClientResponse response) async {
    final statusCode = response.statusCode;
    final body = await response.transform(utf8.decoder).join();
    apiResponces responces = new apiResponces();
    if (statusCode == 200) {
      try {
        responces.statusCode = statusCode;
        responces.responce = jsonDecode(body);
        return responces;
        //return jsonDecode(body);
      } catch (_) {
        throw ("Invalid JSON format");
      }
    } else {
      //return null;
      responces.statusCode = statusCode;
      responces.responce = body;
      return responces;
    }
  }
}

class apiResponces {
  int? statusCode;
  dynamic responce;
}
