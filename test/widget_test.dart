import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:icpg_portal/app.dart';
import 'package:icpg_portal/core/network/api_client.dart';
import 'package:icpg_portal/core/network/api_response.dart';
import 'package:icpg_portal/core/storage/secure_storage.dart';
import 'package:icpg_portal/features/auth/domain/auth_models.dart';
import 'package:icpg_portal/features/auth/presentation/auth_provider.dart';
import 'package:icpg_portal/features/client/data/client_repository.dart';
import 'package:icpg_portal/features/client/domain/client_models.dart';

class _FakeClientRepository extends ClientRepository {
  _FakeClientRepository(super.apiClient);

  @override
  Future<ClientOnboardingData> getOnboarding() async =>
      const ClientOnboardingData();
}

class _FakeSecureStorage extends SecureStorageService {
  _FakeSecureStorage() : super(const FlutterSecureStorage());

  @override
  Future<String?> getToken() async => 'fake-token';
}

class _MockAdapter implements HttpClientAdapter {
  _MockAdapter(this.statusCode, this.body);

  final int statusCode;
  final Map<String, dynamic> body;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return ResponseBody.fromString(
      jsonEncode(body),
      statusCode,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }
}

class _TestAuthNotifier extends AuthNotifier {
  _TestAuthNotifier(this._initial);

  final AuthState _initial;

  @override
  AuthState build() => _initial;

  @override
  Future<void> bootstrap() async {}
}

void main() {
  test('UserModel.can enforces admin and staff permissions', () {
    final staff = UserModel.fromJson({
      'role': 'staff',
      'user': {
        'id': 10,
        'name': 'Alex',
        'email': 'alex@iconicpages.com',
        'permissions': ['leads.view', 'leaves.approve'],
        'is_sales': true,
      },
    });

    expect(staff.isStaff, isTrue);
    expect(staff.can('leads.view'), isTrue);
    expect(staff.can('invoices.delete'), isFalse);

    final admin = UserModel.fromJson({
      'role': 'admin',
      'user': {'id': 1, 'name': 'Admin', 'email': 'admin@iconicpages.com'},
    });
    expect(admin.can('anything.at.all'), isTrue);
  });

  test('PaginatedResponse.fromDynamic handles nested Laravel payloads', () {
    final parsed = PaginatedResponse.fromDynamic(
      {
        'items': [
          {'id': 1, 'name': 'Alpha'},
          {'id': 2, 'name': 'Beta'},
        ],
        'meta': {
          'current_page': 1,
          'last_page': 3,
          'per_page': 2,
          'total': 6,
        },
      },
      (json) => json['name'] as String,
    );

    expect(parsed.items, ['Alpha', 'Beta']);
    expect(parsed.meta.hasMore, isTrue);
    expect(parsed.meta.total, 6);
  });

  testWidgets('Unauthenticated state renders LoginScreen', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authProvider.overrideWith(
            () => _TestAuthNotifier(
              const AuthState(status: AuthStatus.unauthenticated),
            ),
          ),
        ],
        child: const IcpgPortalApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Sign in to continue'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Sign In'), findsOneWidget);
  });

  testWidgets('Client with onboarding_complete=false redirects to onboarding',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          authProvider.overrideWith(
            () => _TestAuthNotifier(
              const AuthState(
                status: AuthStatus.authenticated,
                user: UserModel(
                  id: 99,
                  name: 'Client User',
                  email: 'client@example.com',
                  role: 'client',
                  onboardingComplete: false,
                ),
              ),
            ),
          ),
          clientRepositoryProvider.overrideWith(
            (ref) => _FakeClientRepository(ref.watch(apiClientProvider)),
          ),
        ],
        child: const IcpgPortalApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Client Onboarding'), findsOneWidget);
  });

  test('ApiClient invokes callbacks on 401 and 403 ONBOARDING_REQUIRED',
      () async {
    var unauthorizedCalled = false;
    var onboardingCalled = false;
    final callbacks = ApiClientCallbacks();
    callbacks.onUnauthorized = () {
      unauthorizedCalled = true;
    };
    callbacks.onOnboardingRequired = () {
      onboardingCalled = true;
    };

    final dio401 = Dio()
      ..httpClientAdapter = _MockAdapter(401, {'message': 'Unauthenticated'});
    final client401 = ApiClient(
      storage: _FakeSecureStorage(),
      callbacks: callbacks,
      dio: dio401,
    );

    await expectLater(
      () => client401.get('/me'),
      throwsA(isA<ApiException>().having((e) => e.isUnauthorized, '401', true)),
    );
    expect(unauthorizedCalled, isTrue);

    final dio403 = Dio()
      ..httpClientAdapter = _MockAdapter(403, {
        'code': 'ONBOARDING_REQUIRED',
        'message': 'Complete onboarding first',
      });
    final client403 = ApiClient(
      storage: _FakeSecureStorage(),
      callbacks: callbacks,
      dio: dio403,
    );

    await expectLater(
      () => client403.get('/client/overview'),
      throwsA(
        isA<ApiException>().having((e) => e.isOnboardingRequired, '403', true),
      ),
    );
    expect(onboardingCalled, isTrue);
  });
}
