import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/env.dart';
import '../storage/secure_storage.dart';
import 'api_endpoints.dart';
import 'api_response.dart';

class ApiClientCallbacks {
  VoidCallback? onUnauthorized;
  VoidCallback? onOnboardingRequired;
}

final apiClientCallbacksProvider = Provider<ApiClientCallbacks>(
  (ref) => ApiClientCallbacks(),
);

final apiClientProvider = Provider<ApiClient>((ref) {
  final storage = ref.watch(secureStorageProvider);
  final callbacks = ref.watch(apiClientCallbacksProvider);
  return ApiClient(storage: storage, callbacks: callbacks);
});

class ApiClient {
  ApiClient({
    required this._storage,
    required this._callbacks,
    Dio? dio,
  })  : _dio = dio ??
            Dio(
              BaseOptions(
                baseUrl: Env.apiBaseUrl,
                connectTimeout: const Duration(seconds: 20),
                receiveTimeout: const Duration(seconds: 30),
                sendTimeout: const Duration(seconds: 30),
                headers: const {
                  'Accept': 'application/json',
                  'Content-Type': 'application/json',
                },
              ),
            ) {
    _configureInterceptors();
  }

  final SecureStorageService _storage;
  final ApiClientCallbacks _callbacks;
  final Dio _dio;

  Dio get rawDio => _dio;

  void _configureInterceptors() {
    _dio.interceptors.clear();
    _dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final token = await _storage.getToken();
          if (token != null && token.isNotEmpty) {
            options.headers['Authorization'] = 'Bearer $token';
          }
          if (options.data is FormData) {
            options.headers.remove('Content-Type');
          } else {
            options.headers['Content-Type'] ??= 'application/json';
          }
          handler.next(options);
        },
        onError: (error, handler) {
          final statusCode = error.response?.statusCode;
          final path = error.requestOptions.path;
          final data = error.response?.data;

          if (statusCode == 401 && !_isAuthFormPath(path)) {
            _callbacks.onUnauthorized?.call();
          } else if (statusCode == 403 && data is Map) {
            final code = data['code']?.toString();
            if (code == 'ONBOARDING_REQUIRED') {
              _callbacks.onOnboardingRequired?.call();
            }
          }
          handler.next(error);
        },
      ),
    );

    if (kDebugMode) {
      _dio.interceptors.add(
        LogInterceptor(
          requestBody: false,
          responseBody: false,
          requestHeader: false,
          responseHeader: false,
          error: true,
        ),
      );
    }
  }

  bool _isAuthFormPath(String path) {
    return path.endsWith(ApiEndpoints.login) ||
        path.endsWith(ApiEndpoints.forgotPassword) ||
        path.endsWith(ApiEndpoints.resetPassword) ||
        path.endsWith(ApiEndpoints.logout);
  }

  Future<dynamic> get(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) async {
    try {
      final response = await _dio.get<dynamic>(
        path,
        queryParameters: _cleanQuery(queryParameters),
      );
      return _unwrapEnvelope(response.data, response.statusCode);
    } on DioException catch (e) {
      throw _toApiException(e);
    }
  }

  Future<dynamic> post(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
  }) async {
    try {
      final response = await _dio.post<dynamic>(
        path,
        data: data,
        queryParameters: _cleanQuery(queryParameters),
      );
      return _unwrapEnvelope(response.data, response.statusCode);
    } on DioException catch (e) {
      throw _toApiException(e);
    }
  }

  Future<dynamic> put(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
  }) async {
    try {
      final response = await _dio.put<dynamic>(
        path,
        data: data,
        queryParameters: _cleanQuery(queryParameters),
      );
      return _unwrapEnvelope(response.data, response.statusCode);
    } on DioException catch (e) {
      throw _toApiException(e);
    }
  }

  Future<dynamic> patch(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
  }) async {
    try {
      final response = await _dio.patch<dynamic>(
        path,
        data: data,
        queryParameters: _cleanQuery(queryParameters),
      );
      return _unwrapEnvelope(response.data, response.statusCode);
    } on DioException catch (e) {
      throw _toApiException(e);
    }
  }

  Future<dynamic> delete(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
  }) async {
    try {
      final response = await _dio.delete<dynamic>(
        path,
        data: data,
        queryParameters: _cleanQuery(queryParameters),
      );
      return _unwrapEnvelope(response.data, response.statusCode);
    } on DioException catch (e) {
      throw _toApiException(e);
    }
  }

  Future<dynamic> postMultipart(
    String path, {
    required FormData formData,
    Map<String, dynamic>? queryParameters,
  }) async {
    try {
      final response = await _dio.post<dynamic>(
        path,
        data: formData,
        queryParameters: _cleanQuery(queryParameters),
        options: Options(contentType: 'multipart/form-data'),
      );
      return _unwrapEnvelope(response.data, response.statusCode);
    } on DioException catch (e) {
      throw _toApiException(e);
    }
  }

  Future<Uint8List> downloadBytes(
    String path, {
    Map<String, dynamic>? queryParameters,
  }) async {
    try {
      final response = await _dio.get<List<int>>(
        path,
        queryParameters: _cleanQuery(queryParameters),
        options: Options(
          responseType: ResponseType.bytes,
          headers: const {'Accept': '*/*'},
        ),
      );
      final bytes = response.data;
      if (bytes == null) {
        throw const ApiException(message: 'Empty file response received.');
      }
      return Uint8List.fromList(bytes);
    } on DioException catch (e) {
      throw _toApiException(e);
    }
  }

  Map<String, dynamic>? _cleanQuery(Map<String, dynamic>? query) {
    if (query == null) return null;
    final cleaned = <String, dynamic>{};
    query.forEach((key, value) {
      if (value != null && value.toString().isNotEmpty) {
        cleaned[key] = value;
      }
    });
    return cleaned.isEmpty ? null : cleaned;
  }

  dynamic _unwrapEnvelope(dynamic raw, int? statusCode) {
    if (raw is Map) {
      final map = Map<String, dynamic>.from(raw);
      if (map.containsKey('success')) {
        final ok = asBool(map['success'], fallback: true);
        if (!ok) {
          throw ApiException(
            statusCode: statusCode,
            message: asString(map['message'], fallback: 'Request failed'),
            code: asNullableString(map['code']),
            errors: _parseErrors(map['errors']),
          );
        }
        return map['data'];
      }
      return map;
    }
    return raw;
  }

  ApiException _toApiException(DioException e) {
    final statusCode = e.response?.statusCode;
    final data = e.response?.data;

    if (data is Map) {
      final map = Map<String, dynamic>.from(data);
      final message = asString(
        map['message'],
        fallback: _defaultErrorMessage(statusCode, e),
      );
      return ApiException(
        statusCode: statusCode,
        message: message,
        code: asNullableString(map['code']),
        errors: _parseErrors(map['errors']),
      );
    }

    return ApiException(
      statusCode: statusCode,
      message: _defaultErrorMessage(statusCode, e),
    );
  }

  Map<String, List<String>> _parseErrors(dynamic rawErrors) {
    if (rawErrors is! Map) return const {};
    final result = <String, List<String>>{};
    rawErrors.forEach((key, value) {
      final field = key.toString();
      if (value is List) {
        result[field] = value.map((e) => e.toString()).toList();
      } else if (value != null) {
        result[field] = [value.toString()];
      }
    });
    return result;
  }

  String _defaultErrorMessage(int? statusCode, DioException e) {
    if (e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.receiveTimeout ||
        e.type == DioExceptionType.sendTimeout) {
      return 'Request timed out. Please check your connection.';
    }
    if (e.type == DioExceptionType.connectionError) {
      return 'Unable to reach server. Please check your internet connection.';
    }
    switch (statusCode) {
      case 401:
        return 'Session expired. Please sign in again.';
      case 403:
        return 'You do not have permission to perform this action.';
      case 404:
        return 'Requested resource was not found.';
      case 422:
        return 'Please check the highlighted form fields.';
      case 500:
        return 'Server error occurred. Please try again shortly.';
      default:
        return e.message ?? 'Unexpected network error occurred.';
    }
  }
}

