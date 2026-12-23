import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_response.dart';
import '../../../core/notifications/push_service.dart';
import '../../../core/storage/secure_storage.dart';
import '../data/auth_repository.dart';
import '../domain/auth_models.dart';

enum AuthStatus {
  initializing,
  unauthenticated,
  authenticated,
}

class AuthState {
  const AuthState({
    this.status = AuthStatus.initializing,
    this.user,
    this.meta,
    this.googleAuth = const GoogleAuthAvailability(available: false),
    this.bootError,
  });

  final AuthStatus status;
  final UserModel? user;
  final AppMeta? meta;
  final GoogleAuthAvailability googleAuth;
  final String? bootError;

  bool get isAuthenticated =>
      status == AuthStatus.authenticated && user != null;
  String? get role => user?.role;
  bool get needsClientOnboarding =>
      user != null && user!.isClient && !user!.onboardingComplete;

  AuthState copyWith({
    AuthStatus? status,
    UserModel? user,
    bool clearUser = false,
    AppMeta? meta,
    GoogleAuthAvailability? googleAuth,
    String? bootError,
    bool clearBootError = false,
  }) {
    return AuthState(
      status: status ?? this.status,
      user: clearUser ? null : (user ?? this.user),
      meta: meta ?? this.meta,
      googleAuth: googleAuth ?? this.googleAuth,
      bootError: clearBootError ? null : (bootError ?? this.bootError),
    );
  }
}

final authProvider = NotifierProvider<AuthNotifier, AuthState>(
  AuthNotifier.new,
);

class AuthChangeNotifier extends ChangeNotifier {
  void notify() => notifyListeners();
}

final authChangeNotifierProvider = Provider<AuthChangeNotifier>((ref) {
  final notifier = AuthChangeNotifier();
  ref.listen<AuthState>(authProvider, (_, _) => notifier.notify());
  return notifier;
});

class AuthNotifier extends Notifier<AuthState> {
  @override
  AuthState build() {
    final callbacks = ref.watch(apiClientCallbacksProvider);
    callbacks.onUnauthorized = handleUnauthorized;
    callbacks.onOnboardingRequired = handleOnboardingRequired;
    return const AuthState();
  }

  AuthRepository get _repo => ref.read(authRepositoryProvider);
  SecureStorageService get _storage => ref.read(secureStorageProvider);
  PushService get _push => ref.read(pushServiceProvider);

  Future<void> bootstrap() async {
    state = state.copyWith(
      status: AuthStatus.initializing,
      clearBootError: true,
    );

    AppMeta? meta;
    GoogleAuthAvailability google = const GoogleAuthAvailability(
      available: false,
    );

    try {
      final results = await Future.wait([
        _repo.getMeta(),
        _repo.isGoogleAvailable().catchError(
              (_) => const GoogleAuthAvailability(available: false),
            ),
      ]);
      meta = results[0] as AppMeta;
      google = results[1] as GoogleAuthAvailability;
    } catch (e) {
      // Meta check failure shouldn't trap an already logged-in user if cached,
      // but we record it for display on login/splash retry.
      state = state.copyWith(
        bootError: e is ApiException ? e.message : e.toString(),
      );
    }

    final token = await _storage.getToken();
    if (token == null || token.isEmpty) {
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        clearUser: true,
        meta: meta,
        googleAuth: google,
      );
      return;
    }

    try {
      final savedRole = await _storage.getRole();
      final savedOnboarding = await _storage.getOnboardingComplete();
      final me = await _repo.getMe();
      final resolvedUser = me.copyWith(
        onboardingComplete:
            savedOnboarding ?? me.onboardingComplete,
      );
      final normalizedUser = savedRole != null && savedRole.isNotEmpty
          ? UserModel.fromJson(
              resolvedUser.toCacheJson(),
              roleOverride: savedRole,
              onboardingOverride: savedOnboarding ?? me.onboardingComplete,
            )
          : resolvedUser;

      await _storage.saveCachedUser(normalizedUser.toCacheJson());
      await _push.registerCurrentDevice();

      state = state.copyWith(
        status: AuthStatus.authenticated,
        user: normalizedUser,
        meta: meta,
        googleAuth: google,
        clearBootError: true,
      );
    } on ApiException catch (e) {
      if (e.isUnauthorized) {
        await _storage.clearSession();
        state = state.copyWith(
          status: AuthStatus.unauthenticated,
          clearUser: true,
          meta: meta,
          googleAuth: google,
        );
      } else {
        final cached = await _storage.getCachedUser();
        if (cached != null) {
          state = state.copyWith(
            status: AuthStatus.authenticated,
            user: UserModel.fromJson(cached),
            meta: meta,
            googleAuth: google,
          );
        } else {
          state = state.copyWith(
            status: AuthStatus.unauthenticated,
            clearUser: true,
            meta: meta,
            googleAuth: google,
            bootError: e.message,
          );
        }
      }
    } catch (_) {
      final cached = await _storage.getCachedUser();
      if (cached != null) {
        state = state.copyWith(
          status: AuthStatus.authenticated,
          user: UserModel.fromJson(cached),
          meta: meta,
          googleAuth: google,
        );
      } else {
        state = state.copyWith(
          status: AuthStatus.unauthenticated,
          clearUser: true,
          meta: meta,
          googleAuth: google,
        );
      }
    }
  }

  Future<void> login({
    required String email,
    required String password,
    String deviceName = 'Android App',
  }) async {
    final result = await _repo.login(
      email: email,
      password: password,
      deviceName: deviceName,
    );

    await Future.wait([
      _storage.saveToken(result.token),
      _storage.saveRole(result.role),
      _storage.saveOnboardingComplete(result.onboardingComplete),
      _storage.saveCachedUser(result.user.toCacheJson()),
    ]);

    await _push.registerCurrentDevice(deviceName: deviceName);

    state = state.copyWith(
      status: AuthStatus.authenticated,
      user: result.user,
      clearBootError: true,
    );
  }

  Future<void> refreshMe() async {
    final savedRole = await _storage.getRole();
    final savedOnboarding = await _storage.getOnboardingComplete();
    final me = await _repo.getMe();
    final updated = UserModel.fromJson(
      me.toCacheJson(),
      roleOverride: savedRole ?? me.role,
      onboardingOverride: savedOnboarding ?? me.onboardingComplete,
    );
    await _storage.saveCachedUser(updated.toCacheJson());
    state = state.copyWith(user: updated);
  }

  Future<void> updateProfile({
    required String name,
    String? phone,
  }) async {
    final updated = await _repo.updateProfile(name: name, phone: phone);
    final merged = (state.user ?? updated).copyWith(
      name: updated.name,
      phone: updated.phone,
    );
    await _storage.saveCachedUser(merged.toCacheJson());
    state = state.copyWith(user: merged);
  }

  Future<void> markOnboardingComplete() async {
    await _storage.saveOnboardingComplete(true);
    if (state.user != null) {
      final updated = state.user!.copyWith(onboardingComplete: true);
      await _storage.saveCachedUser(updated.toCacheJson());
      state = state.copyWith(user: updated);
    }
  }

  Future<void> logout() async {
    try {
      await _push.unregisterCurrentDevice();
      await _repo.logout();
    } catch (_) {
      // Always complete local logout even if network call fails.
    } finally {
      await _storage.clearSession();
      state = state.copyWith(
        status: AuthStatus.unauthenticated,
        clearUser: true,
      );
    }
  }

  void handleUnauthorized() {
    if (state.status == AuthStatus.unauthenticated) return;
    _storage.clearSession();
    state = state.copyWith(
      status: AuthStatus.unauthenticated,
      clearUser: true,
    );
  }

  void handleOnboardingRequired() {
    final user = state.user;
    if (user == null || !user.isClient || !user.onboardingComplete) return;
    _storage.saveOnboardingComplete(false);
    final updated = user.copyWith(onboardingComplete: false);
    _storage.saveCachedUser(updated.toCacheJson());
    state = state.copyWith(user: updated);
  }
}

