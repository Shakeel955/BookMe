import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

class ApiResponse<T> {
  final bool success;
  final T? data;
  final String? message;
  final int statusCode;

  ApiResponse({
    required this.success,
    this.data,
    this.message,
    this.statusCode = 200,
  });
}

class ApiService {
  static final ApiService _instance = ApiService._internal();
  factory ApiService() => _instance;
  ApiService._internal();

  static const String _configuredBaseUrl = String.fromEnvironment(
    'BOOKME_API_BASE_URL',
  );
  static const String _configuredApiKey = String.fromEnvironment(
    'BOOKME_API_KEY',
  );
  String _baseUrl = _configuredBaseUrl;
  String _apiKey = _configuredApiKey;
  String? _authToken;

  void setApiKey(String key) {
    _apiKey = key;
  }

  bool get isConfigured => _baseUrl.isNotEmpty && _apiKey.isNotEmpty;

  void setAuthToken(String? token) {
    _authToken = token;
  }

  void setBaseUrl(String url) {
    _baseUrl = url.endsWith('/') ? url.substring(0, url.length - 1) : url;
  }

  Map<String, String> get _headers => {
    'Content-Type': 'application/json',
    'Accept': 'application/json',
    'apikey': _apiKey,
    'Authorization': 'Bearer ${_authToken ?? _apiKey}',
  };

  Future<ApiResponse<dynamic>> get(String endpoint) async {
    if (!isConfigured) {
      return ApiResponse(
        success: false,
        message: 'API configuration is missing.',
        statusCode: 503,
      );
    }
    try {
      final uri = Uri.parse('$_baseUrl$endpoint');
      final response = await http
          .get(uri, headers: _headers)
          .timeout(const Duration(seconds: 8));
      return _processResponse(response);
    } catch (e) {
      if (kDebugMode) print('ApiService GET error on $endpoint: $e');
      return ApiResponse(
        success: false,
        message: 'Network request failed: $e',
        statusCode: 500,
      );
    }
  }

  Future<ApiResponse<dynamic>> post(
    String endpoint,
    Map<String, dynamic> body,
  ) async {
    if (!isConfigured) {
      return ApiResponse(
        success: false,
        message: 'API configuration is missing.',
        statusCode: 503,
      );
    }
    try {
      final uri = Uri.parse('$_baseUrl$endpoint');
      final response = await http
          .post(uri, headers: _headers, body: jsonEncode(body))
          .timeout(const Duration(seconds: 10));
      return _processResponse(response);
    } catch (e) {
      if (kDebugMode) print('ApiService POST error on $endpoint: $e');
      return ApiResponse(
        success: false,
        message: 'Network operation failed: $e',
        statusCode: 500,
      );
    }
  }

  Future<ApiResponse<dynamic>> uploadFile(
    String endpoint,
    String fieldName,
    List<int> fileBytes,
    String filename,
  ) async {
    if (!isConfigured) {
      return ApiResponse(
        success: false,
        message: 'API configuration is missing.',
        statusCode: 503,
      );
    }
    try {
      final uri = Uri.parse('$_baseUrl$endpoint');
      final request = http.MultipartRequest('POST', uri);
      request.headers.addAll(_headers);
      request.files.add(
        http.MultipartFile.fromBytes(fieldName, fileBytes, filename: filename),
      );

      final streamedResponse = await request.send().timeout(
        const Duration(seconds: 15),
      );
      final response = await http.Response.fromStream(streamedResponse);
      return _processResponse(response);
    } catch (e) {
      if (kDebugMode) print('ApiService Upload error on $endpoint: $e');
      return ApiResponse(
        success: false,
        message: 'File upload failed: $e',
        statusCode: 500,
      );
    }
  }

  ApiResponse<dynamic> _processResponse(http.Response response) {
    if (response.statusCode >= 200 && response.statusCode < 300) {
      try {
        final bodyData = jsonDecode(response.body);
        return ApiResponse(
          success: true,
          data: bodyData,
          statusCode: response.statusCode,
        );
      } catch (_) {
        return ApiResponse(
          success: true,
          data: response.body,
          statusCode: response.statusCode,
        );
      }
    } else {
      return ApiResponse(
        success: false,
        message: 'Server responded with status ${response.statusCode}',
        statusCode: response.statusCode,
      );
    }
  }
}
