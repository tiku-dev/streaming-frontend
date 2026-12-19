import 'package:dio/dio.dart';

import '../config/app_config.dart';

/// Standardized exception raised for API and connectivity failures.
class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;

  factory ApiException.fromDio(DioException error) {
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
      case DioExceptionType.transformTimeout:
        return const ApiException(
          'Request timed out. Check your connection and server URL.',
        );
      case DioExceptionType.connectionError:
        return const ApiException(
          'Could not connect to the LiveTV backend. Verify the server is running.',
        );
      case DioExceptionType.badResponse:
        final code = error.response?.statusCode;
        final data = error.response?.data;
        if (data is Map && data['detail'] is String) {
          return ApiException(data['detail'] as String, statusCode: code);
        }
        return ApiException(
          'Server returned an error (${code ?? 'unknown'}).',
          statusCode: code,
        );
      case DioExceptionType.cancel:
        return const ApiException('Request cancelled.');
      case DioExceptionType.badCertificate:
        return const ApiException('SSL certificate verification failed.');
      case DioExceptionType.unknown:
        return ApiException(
          error.message ?? 'Unexpected network error occurred.',
        );
    }
  }
}

/// Factory for configured Dio clients targeting a specific backend base URL.
class ApiClient {
  const ApiClient._();

  static String normalizeBaseUrl(String rawUrl) {
    var trimmed = rawUrl.trim();
    if (trimmed.isEmpty) {
      return AppConfig.defaultApiBaseUrl;
    }
    while (trimmed.endsWith('/')) {
      trimmed = trimmed.substring(0, trimmed.length - 1);
    }
    if (!trimmed.endsWith('/api')) {
      trimmed = '$trimmed/api';
    }
    return trimmed;
  }

  static Dio createDio(String baseUrl) {
    return Dio(
      BaseOptions(
        baseUrl: normalizeBaseUrl(baseUrl),
        connectTimeout: AppConfig.connectTimeout,
        receiveTimeout: AppConfig.receiveTimeout,
        headers: const {
          'Accept': 'application/json',
          'Content-Type': 'application/json',
        },
      ),
    );
  }
}
