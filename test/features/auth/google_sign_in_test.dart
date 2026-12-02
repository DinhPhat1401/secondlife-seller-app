import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:secondlife_app_seller/core/config/app_config.dart';
import 'package:secondlife_app_seller/core/network/api_client.dart';
import 'package:secondlife_app_seller/core/network/error_handler.dart';
import 'package:secondlife_app_seller/core/storage/secure_storage_service.dart';
import 'package:secondlife_app_seller/features/auth/data/auth_repository.dart';
import 'package:secondlife_app_seller/features/auth/data/google_auth_service.dart';
import 'package:secondlife_app_seller/features/auth/domain/user_model.dart';
import 'package:secondlife_app_seller/features/auth/presentation/auth_providers.dart';
import 'package:secondlife_app_seller/features/auth/presentation/login_screen.dart';
import 'package:secondlife_app_seller/features/policy/data/policy_repository.dart';
import 'package:secondlife_app_seller/features/policy/domain/policy_models.dart';

class _FakeGoogleAuthService extends GoogleAuthService {
  GoogleSignInOutcome nextOutcome;
  Object? nextError;
  int signInCalls = 0;
  int signOutCalls = 0;

  _FakeGoogleAuthService({
    this.nextOutcome = const GoogleSignInOutcome.success('google-id-token-123'),
  });

  @override
  Future<GoogleSignInOutcome> signInAndGetIdToken() async {
    signInCalls++;
    if (nextError != null) {
      throw nextError!;
    }
    return nextOutcome;
  }

  @override
  Future<void> signOut() async {
    signOutCalls++;
  }
}

class _FakePolicyRepository extends PolicyRepository {
  PolicyVersionModel currentPolicy;

  _FakePolicyRepository(this.currentPolicy) : super(client: ApiClient());

  @override
  Future<PolicyVersionModel> getCurrentPolicy({
    String type = 'TERMS_OF_SERVICE',
    String? audience,
    String language = 'vi',
    bool forceRefresh = false,
  }) async {
    return currentPolicy;
  }
}

class _FakeAuthRepository extends AuthRepository {
  UserModel? userToReturn;
  Object? errorToThrow;
  final List<Map<String, dynamic>> googleLoginCalls = [];

  _FakeAuthRepository({
    required super.client,
    required super.storage,
    super.googleAuthService,
  });

  @override
  Future<UserModel?> getCurrentUser() async => null;

  @override
  Future<UserModel> loginWithGoogle({
    required String idToken,
    required bool acceptTerms,
    required String acceptedPolicyVersionId,
  }) async {
    googleLoginCalls.add({
      'idToken': idToken,
      'acceptTerms': acceptTerms,
      'acceptedPolicyVersionId': acceptedPolicyVersionId,
    });
    if (errorToThrow != null) {
      final err = errorToThrow!;
      errorToThrow = null;
      throw err;
    }
    return userToReturn!;
  }
}

PolicyVersionModel _samplePolicy({
  String id = 'policy-v1',
  String version = '1.0.0',
}) => PolicyVersionModel(
  id: id,
  policyType: 'TERMS_OF_SERVICE',
  audience: 'ALL_USERS',
  language: 'vi',
  title: 'Điều khoản sử dụng SecondLife',
  version: version,
  contentMarkdown: '# Điều khoản',
  contentHash: 'hash-$version',
  status: 'ACTIVE',
  mandatoryAcceptance: true,
  requiresReacceptance: true,
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('AuthRepository Google Sign-In & Logout', () {
    late HttpServer server;
    late SecureStorageService storage;
    late ApiClient client;
    late _FakeGoogleAuthService fakeGoogleService;
    Map<String, dynamic>? capturedRequestBody;
    String? capturedPath;

    setUp(() async {
      HttpOverrides.global = null;
      FlutterSecureStorage.setMockInitialValues({});
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      await AppConfig.setCustomBaseUrl('http://127.0.0.1:${server.port}');
      storage = SecureStorageService();
      client = ApiClient(storageService: storage);
      fakeGoogleService = _FakeGoogleAuthService();
      capturedRequestBody = null;
      capturedPath = null;

      server.listen((request) async {
        capturedPath = request.uri.path;
        final bodyStr = await utf8.decoder.bind(request).join();
        if (bodyStr.isNotEmpty) {
          capturedRequestBody = jsonDecode(bodyStr) as Map<String, dynamic>;
        }
        request.response.headers.contentType = ContentType.json;
        if (request.uri.path == '/api/auth/google') {
          request.response.statusCode = 200;
          request.response.write(
            jsonEncode({
              'success': true,
              'data': {
                'accessToken': 'sl-access-jwt',
                'refreshToken': 'sl-refresh-jwt',
                'user': {
                  'id': 'user-google-1',
                  'email': 'google.seller@example.com',
                  'fullName': 'Google Seller',
                  'accountStatus': 'ACTIVE',
                  'emailVerified': true,
                },
                'roles': ['BUYER'],
                'permissions': [],
              },
            }),
          );
        } else if (request.uri.path == '/api/auth/logout') {
          request.response.statusCode = 200;
          request.response.write(jsonEncode({'success': true}));
        } else {
          request.response.statusCode = 404;
          request.response.write(jsonEncode({'message': 'Not found'}));
        }
        await request.response.close();
      });
    });

    tearDown(() async {
      client.dispose();
      await server.close(force: true);
    });

    test(
      'loginWithGoogle sends exact payload with MOBILE_SELLER and persists SecondLife JWTs and user',
      () async {
        final repo = AuthRepository(
          client: client,
          storage: storage,
          googleAuthService: fakeGoogleService,
        );

        final user = await repo.loginWithGoogle(
          idToken: 'google-id-token-abc',
          acceptTerms: true,
          acceptedPolicyVersionId: 'policy-v2',
        );

        expect(capturedPath, '/api/auth/google');
        expect(capturedRequestBody, {
          'idToken': 'google-id-token-abc',
          'acceptTerms': true,
          'acceptedPolicyVersionId': 'policy-v2',
          'acceptanceSource': 'MOBILE_SELLER',
        });

        expect(user.id, 'user-google-1');
        expect(user.email, 'google.seller@example.com');
        expect(user.isBuyer, isTrue);
        expect(user.isSeller, isFalse);

        expect(await storage.getAccessToken(), 'sl-access-jwt');
        expect(await storage.getRefreshToken(), 'sl-refresh-jwt');
        final savedUser = await storage.getUser();
        expect(savedUser?['id'], 'user-google-1');
        expect(savedUser?['email'], 'google.seller@example.com');
      },
    );

    test(
      'logout clears SecondLife session AND calls googleAuthService.signOut()',
      () async {
        await storage.saveTokens(
          accessToken: 'sl-access-jwt',
          refreshToken: 'sl-refresh-jwt',
        );
        await storage.saveUser({
          'id': 'user-google-1',
          'email': 'google.seller@example.com',
          'fullName': 'Google Seller',
          'roles': ['BUYER'],
        });

        final repo = AuthRepository(
          client: client,
          storage: storage,
          googleAuthService: fakeGoogleService,
        );

        await repo.logout();

        expect(await storage.getAccessToken(), isNull);
        expect(await storage.getRefreshToken(), isNull);
        expect(await storage.getUser(), isNull);
        expect(fakeGoogleService.signOutCalls, 1);
      },
    );
  });

  group('LoginScreen Google Sign-In widget tests', () {
    Future<({ProviderContainer container, GoRouter router})> pumpLoginScreen(
      WidgetTester tester, {
      required _FakeGoogleAuthService googleService,
      required _FakePolicyRepository policyRepo,
      required _FakeAuthRepository authRepo,
    }) async {
      tester.view.physicalSize = const Size(420, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final router = GoRouter(
        initialLocation: '/login',
        routes: [
          GoRoute(
            path: '/login',
            builder: (_, _) => const LoginScreen(),
          ),
          GoRoute(
            path: '/dashboard',
            builder: (_, _) => const Scaffold(body: Text('DASHBOARD_ROUTE')),
          ),
          GoRoute(
            path: '/seller-onboarding',
            builder: (_, _) =>
                const Scaffold(body: Text('SELLER_ONBOARDING_ROUTE')),
          ),
          GoRoute(
            path: '/unauthorized',
            builder: (_, _) =>
                const Scaffold(body: Text('UNAUTHORIZED_ROUTE')),
          ),
          GoRoute(
            path: '/terms-of-service',
            builder: (_, _) => const Scaffold(body: Text('TERMS_ROUTE')),
          ),
        ],
      );
      addTearDown(router.dispose);

      final container = ProviderContainer(
        overrides: [
          googleAuthServiceProvider.overrideWithValue(googleService),
          policyRepositoryProvider.overrideWithValue(policyRepo),
          authRepositoryProvider.overrideWithValue(authRepo),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();

      return (container: container, router: router);
    }

    testWidgets(
      'Buyer-only user returned by Google Sign-In routes to /seller-onboarding (NOT /dashboard)',
      (tester) async {
        FlutterSecureStorage.setMockInitialValues({});
        final storage = SecureStorageService();
        final client = ApiClient(storageService: storage);
        addTearDown(client.dispose);

        final googleService = _FakeGoogleAuthService();
        final policyRepo = _FakePolicyRepository(_samplePolicy());
        final authRepo = _FakeAuthRepository(
          client: client,
          storage: storage,
          googleAuthService: googleService,
        )..userToReturn = UserModel(
          id: 'buyer-1',
          email: 'newbuyer@gmail.com',
          fullName: 'New Buyer',
          accountStatus: 'ACTIVE',
          emailVerified: true,
          roles: const ['BUYER'],
          permissions: const [],
        );

        await pumpLoginScreen(
          tester,
          googleService: googleService,
          policyRepo: policyRepo,
          authRepo: authRepo,
        );

        // Check terms on LoginScreen first
        await tester.ensureVisible(find.byType(Checkbox));
        await tester.tap(find.byType(Checkbox));
        await tester.pumpAndSettle();

        // Tap Google Sign-In button
        final googleBtn = find.text('Tiếp tục với Google');
        await tester.ensureVisible(googleBtn);
        await tester.tap(googleBtn);
        await tester.pumpAndSettle();

        expect(find.text('SELLER_ONBOARDING_ROUTE'), findsOneWidget);
        expect(find.text('DASHBOARD_ROUTE'), findsNothing);
        expect(authRepo.googleLoginCalls.length, 1);
      },
    );

    testWidgets(
      'Approved Seller user returned by Google Sign-In routes to /dashboard',
      (tester) async {
        FlutterSecureStorage.setMockInitialValues({});
        final storage = SecureStorageService();
        final client = ApiClient(storageService: storage);
        addTearDown(client.dispose);

        final googleService = _FakeGoogleAuthService();
        final policyRepo = _FakePolicyRepository(_samplePolicy());
        final authRepo = _FakeAuthRepository(
          client: client,
          storage: storage,
          googleAuthService: googleService,
        )..userToReturn = UserModel(
          id: 'seller-1',
          email: 'approved.seller@gmail.com',
          fullName: 'Approved Seller',
          accountStatus: 'ACTIVE',
          emailVerified: true,
          roles: const ['BUYER', 'SELLER'],
          permissions: const [],
        );

        await pumpLoginScreen(
          tester,
          googleService: googleService,
          policyRepo: policyRepo,
          authRepo: authRepo,
        );

        await tester.ensureVisible(find.byType(Checkbox));
        await tester.tap(find.byType(Checkbox));
        await tester.pumpAndSettle();

        final googleBtn = find.text('Tiếp tục với Google');
        await tester.ensureVisible(googleBtn);
        await tester.tap(googleBtn);
        await tester.pumpAndSettle();

        expect(find.text('DASHBOARD_ROUTE'), findsOneWidget);
        expect(find.text('SELLER_ONBOARDING_ROUTE'), findsNothing);
      },
    );

    testWidgets('Cancelled Google Sign-In does not show error', (tester) async {
      FlutterSecureStorage.setMockInitialValues({});
      final storage = SecureStorageService();
      final client = ApiClient(storageService: storage);
      addTearDown(client.dispose);

      final googleService = _FakeGoogleAuthService(
        nextOutcome: const GoogleSignInOutcome.cancelled(),
      );
      final policyRepo = _FakePolicyRepository(_samplePolicy());
      final authRepo = _FakeAuthRepository(
        client: client,
        storage: storage,
        googleAuthService: googleService,
      );

      await pumpLoginScreen(
        tester,
        googleService: googleService,
        policyRepo: policyRepo,
        authRepo: authRepo,
      );

      await tester.ensureVisible(find.byType(Checkbox));
      await tester.tap(find.byType(Checkbox));
      await tester.pumpAndSettle();

      final googleBtn = find.text('Tiếp tục với Google');
      await tester.ensureVisible(googleBtn);
      await tester.tap(googleBtn);
      await tester.pumpAndSettle();

      expect(find.byType(SnackBar), findsNothing);
      expect(authRepo.googleLoginCalls, isEmpty);
      expect(find.text('SecondLife Người Bán'), findsOneWidget);
    });

    testWidgets(
      'Unchecked terms opens consent sheet with confirm disabled until checked',
      (tester) async {
        FlutterSecureStorage.setMockInitialValues({});
        final storage = SecureStorageService();
        final client = ApiClient(storageService: storage);
        addTearDown(client.dispose);

        final googleService = _FakeGoogleAuthService();
        final policyRepo = _FakePolicyRepository(_samplePolicy());
        final authRepo = _FakeAuthRepository(
          client: client,
          storage: storage,
          googleAuthService: googleService,
        )..userToReturn = UserModel(
          id: 'buyer-2',
          email: 'sheet.buyer@gmail.com',
          fullName: 'Sheet Buyer',
          accountStatus: 'ACTIVE',
          emailVerified: true,
          roles: const ['BUYER'],
          permissions: const [],
        );

        await pumpLoginScreen(
          tester,
          googleService: googleService,
          policyRepo: policyRepo,
          authRepo: authRepo,
        );

        // Leave terms unchecked and tap Google Sign-In
        final googleBtn = find.text('Tiếp tục với Google');
        await tester.ensureVisible(googleBtn);
        await tester.tap(googleBtn);
        await tester.pumpAndSettle();

        // Consent sheet appears; Google SDK NOT called yet
        expect(googleService.signInCalls, 0);
        final confirmBtnFinder = find.widgetWithText(
          FilledButton,
          'Xác nhận & Tiếp tục',
        );
        expect(confirmBtnFinder, findsOneWidget);
        expect(tester.widget<FilledButton>(confirmBtnFinder).onPressed, isNull);

        // Check the checkbox inside the bottom sheet (last Checkbox in tree)
        await tester.tap(find.byType(Checkbox).last);
        await tester.pumpAndSettle();

        expect(
          tester.widget<FilledButton>(confirmBtnFinder).onPressed,
          isNotNull,
        );

        // Confirm -> triggers Google Sign-In and routes to /seller-onboarding
        await tester.tap(confirmBtnFinder);
        await tester.pumpAndSettle();

        expect(googleService.signInCalls, 1);
        expect(find.text('SELLER_ONBOARDING_ROUTE'), findsOneWidget);
      },
    );

    testWidgets(
      'Locked/403 error displays message and does not authenticate',
      (tester) async {
        FlutterSecureStorage.setMockInitialValues({});
        final storage = SecureStorageService();
        final client = ApiClient(storageService: storage);
        addTearDown(client.dispose);

        final googleService = _FakeGoogleAuthService();
        final policyRepo = _FakePolicyRepository(_samplePolicy());
        final authRepo = _FakeAuthRepository(
          client: client,
          storage: storage,
          googleAuthService: googleService,
        )..errorToThrow = AppException(
          message: 'Tài khoản của bạn đã bị khóa.',
          statusCode: 403,
        );

        final result = await pumpLoginScreen(
          tester,
          googleService: googleService,
          policyRepo: policyRepo,
          authRepo: authRepo,
        );

        await tester.ensureVisible(find.byType(Checkbox));
        await tester.tap(find.byType(Checkbox));
        await tester.pumpAndSettle();

        final googleBtn = find.text('Tiếp tục với Google');
        await tester.ensureVisible(googleBtn);
        await tester.tap(googleBtn);
        await tester.pumpAndSettle();

        expect(find.text('Tài khoản của bạn đã bị khóa.'), findsOneWidget);
        expect(
          result.container.read(authNotifierProvider).isAuthenticated,
          isFalse,
        );
        expect(find.text('DASHBOARD_ROUTE'), findsNothing);
        expect(find.text('SELLER_ONBOARDING_ROUTE'), findsNothing);
      },
    );

    testWidgets(
      '409 outdated policy refreshes policy, unchecks terms, and re-prompts consent sheet',
      (tester) async {
        FlutterSecureStorage.setMockInitialValues({});
        final storage = SecureStorageService();
        final client = ApiClient(storageService: storage);
        addTearDown(client.dispose);

        final googleService = _FakeGoogleAuthService();
        final policyRepo = _FakePolicyRepository(
          _samplePolicy(id: 'policy-v1', version: '1.0.0'),
        );
        final authRepo = _FakeAuthRepository(
          client: client,
          storage: storage,
          googleAuthService: googleService,
        )
          ..errorToThrow = AppException(
            message: 'Phiên bản chính sách đã cũ.',
            statusCode: 409,
          )
          ..userToReturn = UserModel(
            id: 'buyer-3',
            email: 'buyer409@gmail.com',
            fullName: 'Buyer 409',
            accountStatus: 'ACTIVE',
            emailVerified: true,
            roles: const ['BUYER'],
            permissions: const [],
          );

        await pumpLoginScreen(
          tester,
          googleService: googleService,
          policyRepo: policyRepo,
          authRepo: authRepo,
        );

        await tester.ensureVisible(find.byType(Checkbox));
        await tester.tap(find.byType(Checkbox));
        await tester.pumpAndSettle();

        // Update policy to v2 before tapping Google Sign-In so refresh returns v2
        policyRepo.currentPolicy = _samplePolicy(
          id: 'policy-v2',
          version: '2.0.0',
        );

        final googleBtn = find.text('Tiếp tục với Google');
        await tester.ensureVisible(googleBtn);
        await tester.tap(googleBtn);
        await tester.pumpAndSettle();

        // Consent sheet re-prompted with new version 2.0.0
        expect(find.text('Phiên bản 2.0.0'), findsOneWidget);
        final confirmBtnFinder = find.widgetWithText(
          FilledButton,
          'Xác nhận & Tiếp tục',
        );
        expect(tester.widget<FilledButton>(confirmBtnFinder).onPressed, isNull);

        await tester.tap(find.byType(Checkbox).last);
        await tester.pumpAndSettle();
        await tester.tap(confirmBtnFinder);
        await tester.pumpAndSettle();

        expect(authRepo.googleLoginCalls.length, 2);
        expect(authRepo.googleLoginCalls[0]['acceptedPolicyVersionId'], 'policy-v1');
        expect(authRepo.googleLoginCalls[1]['acceptedPolicyVersionId'], 'policy-v2');
        expect(find.text('SELLER_ONBOARDING_ROUTE'), findsOneWidget);
      },
    );
  });
}
