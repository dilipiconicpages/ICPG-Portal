import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../config/env.dart';
import '../network/api_client.dart';
import '../network/api_endpoints.dart';
import '../network/api_response.dart';
import '../storage/secure_storage.dart';

final pushServiceProvider = Provider<PushService>((ref) {
  return PushService(
    apiClient: ref.watch(apiClientProvider),
    storage: ref.watch(secureStorageProvider),
  );
});

class RegisteredDevice {
  const RegisteredDevice({
    required this.token,
    required this.platform,
    this.deviceName,
    this.appVersion,
    this.lastActiveAt,
  });

  final String token;
  final String platform;
  final String? deviceName;
  final String? appVersion;
  final String? lastActiveAt;

  factory RegisteredDevice.fromJson(Map<String, dynamic> json) {
    return RegisteredDevice(
      token: asString(json['token']),
      platform: asString(json['platform'], fallback: 'android'),
      deviceName: asNullableString(json['device_name']),
      appVersion: asNullableString(json['app_version']),
      lastActiveAt: asNullableString(
        json['last_used_at'] ?? json['updated_at'] ?? json['created_at'],
      ),
    );
  }
}

class PushService {
  PushService({
    required this._apiClient,
    required this._storage,
  });

  final ApiClient _apiClient;
  final SecureStorageService _storage;

  String get _platformLabel {
    if (kIsWeb) return 'web';
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return 'android';
      case TargetPlatform.iOS:
        return 'ios';
      default:
        return 'android';
    }
  }

  Future<void> registerCurrentDevice({
    String? fcmToken,
    String deviceName = 'Android Device',
  }) async {
    try {
      if (fcmToken != null && fcmToken.isNotEmpty) {
        await _storage.saveFcmToken(fcmToken);
      }
      final token = fcmToken?.isNotEmpty == true
          ? fcmToken!
          : await _storage.getOrCreateDevicePushToken();

      await _apiClient.post(
        ApiEndpoints.devicesRegister,
        data: {
          'token': token,
          'platform': _platformLabel,
          'device_name': deviceName,
          'app_version': Env.appVersion,
        },
      );
    } catch (_) {
      // Device registration should never block authentication flow.
    }
  }

  Future<void> unregisterCurrentDevice() async {
    try {
      final token = await _storage.getOrCreateDevicePushToken();
      await _apiClient.post(
        ApiEndpoints.devicesUnregister,
        data: {'token': token},
      );
    } catch (_) {
      // Best-effort cleanup before logout.
    }
  }

  Future<List<RegisteredDevice>> getDevices() async {
    final data = await _apiClient.get(ApiEndpoints.devices);
    return extractMapList(
      data,
      keys: const ['devices', 'items', 'data'],
    ).map(RegisteredDevice.fromJson).toList();
  }

  Future<void> deleteDevice(String deviceToken) async {
    await _apiClient.delete(ApiEndpoints.device(deviceToken));
  }
}

