import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/network/api_response.dart';
import '../domain/auth_models.dart';

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(ref.watch(apiClientProvider));
});

class AuthRepository {
  AuthRepository(this._apiClient);

  final ApiClient _apiClient;

  Future<AppMeta> getMeta() async {
    final data = await _apiClient.get(ApiEndpoints.meta);
    return AppMeta.fromJson(asMap(data));
  }

  Future<GoogleAuthAvailability> isGoogleAvailable() async {
    final data = await _apiClient.get(ApiEndpoints.googleAvailable);
    return GoogleAuthAvailability.fromJson(asMap(data));
  }

  Future<LoginResult> login({
    required String email,
    required String password,
    required String deviceName,
  }) async {
    final data = await _apiClient.post(
      ApiEndpoints.login,
      data: {
        'email': email.trim(),
        'password': password,
        'device_name': deviceName,
      },
    );
    return LoginResult.fromJson(asMap(data));
  }

  Future<UserModel> getMe() async {
    final data = await _apiClient.get(ApiEndpoints.me);
    return UserModel.fromJson(asMap(data));
  }

  Future<UserModel> updateProfile({
    required String name,
    String? phone,
  }) async {
    final data = await _apiClient.put(
      ApiEndpoints.me,
      data: {
        'name': name.trim(),
        if (phone != null) 'phone': phone.trim(),
      },
    );
    return UserModel.fromJson(asMap(data));
  }

  Future<void> changePassword({
    required String currentPassword,
    required String password,
    required String passwordConfirmation,
  }) async {
    await _apiClient.post(
      ApiEndpoints.changePassword,
      data: {
        'current_password': currentPassword,
        'password': password,
        'password_confirmation': passwordConfirmation,
      },
    );
  }

  Future<void> logout() async {
    await _apiClient.post(ApiEndpoints.logout);
  }

  Future<String> forgotPassword(String email) async {
    final data = await _apiClient.post(
      ApiEndpoints.forgotPassword,
      data: {'email': email.trim()},
    );
    final map = asMap(data);
    return asString(
      map['message'],
      fallback: 'OTP sent to your email address.',
    );
  }

  Future<void> resetPassword({
    required String email,
    required String otp,
    required String password,
    required String passwordConfirmation,
  }) async {
    await _apiClient.post(
      ApiEndpoints.resetPassword,
      data: {
        'email': email.trim(),
        'otp': otp.trim(),
        'password': password,
        'password_confirmation': passwordConfirmation,
      },
    );
  }
}

