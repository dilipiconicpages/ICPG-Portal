import 'dart:convert';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

final secureStorageProvider = Provider<SecureStorageService>(
  (ref) => SecureStorageService(),
);

class SecureStorageService {
  SecureStorageService([FlutterSecureStorage? storage])
      : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;
  final Map<String, String> _memoryFallback = {};

  Future<String?> _read(String key) async {
    try {
      return await _storage.read(key: key);
    } catch (_) {
      return _memoryFallback[key];
    }
  }

  Future<void> _write(String key, String value) async {
    _memoryFallback[key] = value;
    try {
      await _storage.write(key: key, value: value);
    } catch (_) {}
  }

  Future<void> _delete(String key) async {
    _memoryFallback.remove(key);
    try {
      await _storage.delete(key: key);
    } catch (_) {}
  }

  static const _tokenKey = 'auth_token';
  static const _roleKey = 'auth_role';
  static const _onboardingKey = 'onboarding_complete';
  static const _userKey = 'auth_user_json';
  static const _fcmTokenKey = 'fcm_token';
  static const _fallbackDeviceTokenKey = 'fallback_device_token';

  Future<String?> getToken() => _read(_tokenKey);

  Future<void> saveToken(String token) => _write(_tokenKey, token);

  Future<String?> getRole() => _read(_roleKey);

  Future<void> saveRole(String role) => _write(_roleKey, role);

  Future<bool?> getOnboardingComplete() async {
    final val = await _read(_onboardingKey);
    if (val == null) return null;
    return val == 'true';
  }

  Future<void> saveOnboardingComplete(bool value) =>
      _write(_onboardingKey, value.toString());

  Future<Map<String, dynamic>?> getCachedUser() async {
    final raw = await _read(_userKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return decoded;
      if (decoded is Map) return Map<String, dynamic>.from(decoded);
    } catch (_) {
      return null;
    }
    return null;
  }

  Future<void> saveCachedUser(Map<String, dynamic> userJson) =>
      _write(_userKey, jsonEncode(userJson));

  Future<String?> getFcmToken() => _read(_fcmTokenKey);

  Future<void> saveFcmToken(String token) => _write(_fcmTokenKey, token);

  Future<void> clearFcmToken() => _delete(_fcmTokenKey);

  Future<String> getOrCreateDevicePushToken() async {
    final existingFcm = await getFcmToken();
    if (existingFcm != null && existingFcm.isNotEmpty) return existingFcm;

    final existingFallback = await _read(_fallbackDeviceTokenKey);
    if (existingFallback != null && existingFallback.isNotEmpty) {
      return existingFallback;
    }

    final random = Random.secure();
    final suffix = List.generate(
      24,
      (_) => random.nextInt(36).toRadixString(36),
    ).join();
    final generated = 'android-device-$suffix';
    await _write(_fallbackDeviceTokenKey, generated);
    return generated;
  }

  Future<void> clearSession() async {
    await Future.wait([
      _delete(_tokenKey),
      _delete(_roleKey),
      _delete(_onboardingKey),
      _delete(_userKey),
    ]);
  }
}

