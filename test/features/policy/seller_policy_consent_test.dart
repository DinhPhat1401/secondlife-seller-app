import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:secondlife_app_seller/core/config/app_config.dart';
import 'package:secondlife_app_seller/core/network/api_client.dart';
import 'package:secondlife_app_seller/core/network/error_handler.dart';
import 'package:secondlife_app_seller/core/storage/secure_storage_service.dart';
import 'package:secondlife_app_seller/features/auth/domain/user_model.dart';
import 'package:secondlife_app_seller/features/auth/presentation/auth_providers.dart';
import 'package:secondlife_app_seller/features/onboarding/domain/seller_onboarding_model.dart';
import 'package:secondlife_app_seller/features/onboarding/presentation/onboarding_providers.dart';
import 'package:secondlife_app_seller/features/onboarding/presentation/screens/steps/shop_info_step.dart';
import 'package:secondlife_app_seller/features/policy/data/policy_repository.dart';
import 'package:secondlife_app_seller/features/policy/domain/policy_models.dart';
import 'package:secondlife_app_seller/features/policy/presentation/policy_reacceptance_dialog.dart';
import 'package:secondlife_app_seller/features/policy/presentation/terms_of_service_screen.dart';

class _AcceptCall {
  final String policyVersionId;
  final String source;
  final String context;
  final String locale;

  const _AcceptCall({
    required this.policyVersionId,
    required this.source,
    required this.context,
    required this.locale,
  });
}

class _FakePolicyRepository extends PolicyRepository {
  _FakePolicyRepository() : super(client: ApiClient());

  List<PolicyAcceptanceStatusModel> pendingQueue = [];
  List<String> userRoles = const ['BUYER', 'SELLER'];
  Map<String, PolicyVersionModel> versionsById = {};
  Map<String, PolicyVersionModel> currentByType = {};
  Map<String, List<PolicyVersionModel>> historyByType = {};
  Map<String, PolicyAcceptanceStatusModel> acceptanceStatusByType = {};

  bool throwOfflineOnPending = false;
  bool throwErrorOnGetVersion = false;
  bool throw409OnNextAccept = false;
  PolicyAcceptanceStatusModel? replacementAfter409;
  int pendingCallCount = 0;

  final List<_AcceptCall> acceptCalls = [];

  @override
  Future<PolicyVersionModel> getCurrentPolicy({
    String type = 'TERMS_OF_SERVICE',
    String? audience,
    String language = 'vi',
    bool forceRefresh = false,
  }) async {
    final doc = currentByType[type];
    if (doc == null) {
      throw AppException(
        message: 'Không tìm thấy chính sách đang hiệu lực.',
        statusCode: 404,
        errorCode: 'POLICY_NOT_FOUND',
      );
    }
    return doc;
  }

  @override
  Future<PolicyVersionModel> getPolicyVersion(
    String versionId, {
    bool forceRefresh = false,
  }) async {
    if (throwErrorOnGetVersion) {
      throw AppException(
        message: 'Không thể kết nối đến máy chủ. Vui lòng kiểm tra mạng.',
      );
    }
    final doc = versionsById[versionId];
    if (doc == null) {
      throw AppException(
        message: 'Không tìm thấy phiên bản điều khoản.',
        statusCode: 404,
      );
    }
    return doc;
  }

  @override
  Future<List<PolicyVersionModel>> listPublishedVersions({
    String type = 'TERMS_OF_SERVICE',
    String? audience,
    String language = 'vi',
  }) async {
    return historyByType[type] ?? const [];
  }

  @override
  Future<PolicyAcceptanceStatusModel> getAcceptanceStatus({
    String type = 'TERMS_OF_SERVICE',
    String? audience,
    String language = 'vi',
  }) async {
    final status = acceptanceStatusByType[type];
    if (status == null) {
      throw AppException(message: 'Not found', statusCode: 404);
    }
    return status;
  }

  @override
  Future<PendingPoliciesModel> getPendingPolicies({
    String language = 'vi',
  }) async {
    pendingCallCount++;
    if (throwOfflineOnPending) {
      throw AppException(
        message: 'Không thể kết nối đến máy chủ. Vui lòng kiểm tra cổng mạng.',
      );
    }
    return PendingPoliciesModel(
      hasPending: pendingQueue.isNotEmpty,
      pendingCount: pendingQueue.length,
      pendingPolicies: List.of(pendingQueue),
      userRoles: userRoles,
    );
  }

  @override
  Future<PolicyAcceptanceStatusModel> acceptPolicy({
    required String policyVersionId,
    String source = 'MOBILE_SELLER',
    String context = 'POLICY_UPDATE',
    String locale = 'vi',
  }) async {
    acceptCalls.add(
      _AcceptCall(
        policyVersionId: policyVersionId,
        source: source,
        context: context,
        locale: locale,
      ),
    );
    if (throw409OnNextAccept) {
      throw409OnNextAccept = false;
      if (replacementAfter409 != null) {
        pendingQueue = [replacementAfter409!];
      }
      throw AppException(
        message: 'Policy version superseded',
        statusCode: 409,
        errorCode: 'POLICY_VERSION_CONFLICT',
      );
    }
    final matched = pendingQueue
        .where((p) => p.activePolicyVersionId == policyVersionId)
        .toList();
    pendingQueue.removeWhere((p) => p.activePolicyVersionId == policyVersionId);
    final base = matched.isNotEmpty
        ? matched.first
        : PolicyAcceptanceStatusModel(
            policyType: 'SELLER_TERMS',
            audience: 'SELLER',
            activePolicyVersionId: policyVersionId,
            activeVersion: '1.0.0',
            activeTitle: 'Điều khoản Người bán',
            requiresAcceptance: true,
            acceptedCurrentVersion: true,
          );
    return PolicyAcceptanceStatusModel(
      policyType: base.policyType,
      audience: base.audience,
      language: base.language,
      activePolicyVersionId: base.activePolicyVersionId,
      activeVersion: base.activeVersion,
      activeTitle: base.activeTitle,
      requiresAcceptance: false,
      acceptedCurrentVersion: true,
      acceptedAt: DateTime.now(),
    );
  }
}

class _StubAuthNotifier extends AuthNotifier {
  final AuthState initial;

  _StubAuthNotifier(this.initial);

  @override
  AuthState build() => initial;

  @override
  Future<void> logout() async {
    ref.read(policyConsentNotifierProvider.notifier).reset();
    state = const AuthState(status: AuthStatus.unauthenticated);
  }
}

class _StubOnboardingNotifier extends OnboardingNotifier {
  final OnboardingFlowState initial;
  int saveShopInfoCalls = 0;

  _StubOnboardingNotifier(this.initial);

  @override
  OnboardingFlowState build() => initial;

  @override
  Future<bool> saveShopInfo({
    required String shopName,
    required String email,
    required String phone,
    required PickupAddressModel pickupAddress,
  }) async {
    saveShopInfoCalls++;
    return true;
  }
}

PolicyAcceptanceStatusModel _tosPending() => PolicyAcceptanceStatusModel(
  policyType: 'TERMS_OF_SERVICE',
  audience: 'ALL_USERS',
  language: 'vi',
  activePolicyVersionId: 'ver-tos-2',
  activeVersion: '2.0.0',
  activeTitle: 'Điều khoản sử dụng SecondLife',
  changeSummary: 'Cập nhật quy định giao dịch ký quỹ và xử lý tranh chấp.',
  requiresAcceptance: true,
  acceptedCurrentVersion: false,
  lastAcceptedVersion: '1.0.0',
);

PolicyAcceptanceStatusModel _sellerPending() => PolicyAcceptanceStatusModel(
  policyType: 'SELLER_TERMS',
  audience: 'SELLER',
  language: 'vi',
  activePolicyVersionId: 'ver-seller-1',
  activeVersion: '1.1.0',
  activeTitle: 'Điều khoản dành cho Người bán SecondLife',
  changeSummary: 'Bổ sung nghĩa vụ đóng gói và bàn giao hàng cho Lalamove.',
  requiresAcceptance: true,
  acceptedCurrentVersion: false,
);

PolicyVersionModel _tosDocV2() => PolicyVersionModel(
  id: 'ver-tos-2',
  policyType: 'TERMS_OF_SERVICE',
  audience: 'ALL_USERS',
  language: 'vi',
  title: 'Điều khoản sử dụng SecondLife',
  version: '2.0.0',
  contentMarkdown: '''
# Điều khoản sử dụng SecondLife

## 1. Quy định chung
Nội dung điều khoản chung được tải trực tiếp từ máy chủ.

## 2. Cơ chế ký quỹ Escrow
Tiền hàng được bảo vệ an toàn cho đến khi hoàn tất kiểm tra.
''',
  contentHash: 'hash-tos-2',
  changeSummary: 'Cập nhật quy định giao dịch ký quỹ và xử lý tranh chấp.',
  status: 'ACTIVE',
  mandatoryAcceptance: true,
  requiresReacceptance: true,
  publishedAt: DateTime(2026, 11, 1, 9, 0),
  effectiveAt: DateTime(2026, 11, 1, 9, 0),
);

PolicyVersionModel _tosDocV1() => PolicyVersionModel(
  id: 'ver-tos-1',
  policyType: 'TERMS_OF_SERVICE',
  audience: 'ALL_USERS',
  language: 'vi',
  title: 'Điều khoản sử dụng SecondLife',
  version: '1.0.0',
  contentMarkdown: '''
# Điều khoản sử dụng SecondLife (Bản cũ)

## 1. Phạm vi áp dụng
Nội dung phiên bản lịch sử 1.0.0.
''',
  contentHash: 'hash-tos-1',
  status: 'SUPERSEDED',
  mandatoryAcceptance: true,
  requiresReacceptance: true,
  publishedAt: DateTime(2026, 1, 1, 9, 0),
  effectiveAt: DateTime(2026, 1, 1, 9, 0),
);

PolicyVersionModel _sellerDocV1() => PolicyVersionModel(
  id: 'ver-seller-1',
  policyType: 'SELLER_TERMS',
  audience: 'SELLER',
  language: 'vi',
  title: 'Điều khoản dành cho Người bán SecondLife',
  version: '1.1.0',
  contentMarkdown: '''
# Điều khoản dành cho Người bán

## 1. Nghĩa vụ Người bán
Người bán cam kết mô tả trung thực tình trạng sản phẩm gia dụng cũ.

## 2. Vận chuyển & Đối soát
Đóng gói đúng quy chuẩn trước khi bàn giao tài xế.
''',
  contentHash: 'hash-seller-1',
  changeSummary: 'Bổ sung nghĩa vụ đóng gói và bàn giao hàng cho Lalamove.',
  status: 'ACTIVE',
  mandatoryAcceptance: true,
  requiresReacceptance: true,
  publishedAt: DateTime(2026, 11, 15, 10, 30),
  effectiveAt: DateTime(2026, 11, 15, 10, 30),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('PendingPoliciesModel multi-role parsing', () {
    test('parses multi-role BUYER + SELLER pending policies accurately', () {
      final model = PendingPoliciesModel.fromJson({
        'hasPending': true,
        'pendingCount': 2,
        'userRoles': ['BUYER', 'SELLER'],
        'pendingPolicies': [
          {
            'policyType': 'TERMS_OF_SERVICE',
            'audience': 'ALL_USERS',
            'language': 'vi',
            'activePolicyVersionId': 'ver-tos-2',
            'activeVersion': '2.0.0',
            'activeTitle': 'Điều khoản sử dụng SecondLife',
            'changeSummary': 'Cập nhật quy định mới',
            'mandatoryAcceptance': true,
            'requiresReacceptance': true,
            'requiresAcceptance': true,
            'acceptedCurrentVersion': false,
            'lastAcceptedVersion': '1.0.0',
          },
          {
            'policyType': 'SELLER_TERMS',
            'audience': 'SELLER',
            'language': 'vi',
            'activePolicyVersionId': 'ver-seller-1',
            'activeVersion': '1.1.0',
            'activeTitle': 'Điều khoản dành cho Người bán SecondLife',
            'changeSummary': 'Quy định đóng gói mới',
            'mandatoryAcceptance': true,
            'requiresReacceptance': true,
            'requiresAcceptance': true,
            'acceptedCurrentVersion': false,
          },
        ],
      });

      expect(model.hasPending, isTrue);
      expect(model.pendingCount, 2);
      expect(model.userRoles, ['BUYER', 'SELLER']);
      expect(model.pendingPolicies.length, 2);
      expect(model.hasPendingType('TERMS_OF_SERVICE'), isTrue);
      expect(model.hasPendingType('SELLER_TERMS'), isTrue);

      final first = model.pendingPolicies[0];
      expect(first.audience, 'ALL_USERS');
      expect(first.audienceLabel, 'Tất cả người dùng');
      expect(first.needsConsent, isTrue);

      final second = model.pendingPolicies[1];
      expect(second.audience, 'SELLER');
      expect(second.audienceLabel, 'Người bán');
      expect(second.policyTypeLabel, 'Điều khoản Người bán');
      expect(second.changeSummary, 'Quy định đóng gói mới');
    });
  });

  group('428 Enforcement in ApiClient & AppException', () {
    test(
      'ApiClient emits onPolicyAcceptanceRequired on HTTP 428 and AppException maps it',
      () async {
        HttpOverrides.global = null;
        FlutterSecureStorage.setMockInitialValues({});
        final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
        addTearDown(() => server.close(force: true));

        await AppConfig.setCustomBaseUrl('http://127.0.0.1:${server.port}');
        final storage = SecureStorageService();
        await storage.saveTokens(
          accessToken: 'valid-token',
          refreshToken: 'refresh-token',
        );
        final client = ApiClient(storageService: storage);
        addTearDown(client.dispose);

        server.listen((request) async {
          request.response.statusCode = 428;
          request.response.headers.contentType = ContentType.json;
          request.response.write(
            jsonEncode({
              'success': false,
              'code': 'POLICY_ACCEPTANCE_REQUIRED',
              'message':
                  'Bạn cần đọc và đồng ý phiên bản điều khoản bắt buộc mới nhất trước khi tiếp tục thao tác này.',
            }),
          );
          await request.response.close();
        });

        var emittedCount = 0;
        final sub = client.onPolicyAcceptanceRequired.listen(
          (_) => emittedCount++,
        );
        addTearDown(sub.cancel);

        AppException? caught;
        try {
          await client.post('/api/v1/posts/init', data: {});
        } on AppException catch (e) {
          caught = e;
        }

        await Future<void>.delayed(const Duration(milliseconds: 20));
        expect(emittedCount, 1);
        expect(caught, isNotNull);
        expect(caught!.statusCode, 428);
        expect(caught.errorCode, 'POLICY_ACCEPTANCE_REQUIRED');
      },
    );

    test('AppException.fromDio handles raw 428 without error code', () {
      final req = RequestOptions(path: '/api/v1/posts');
      final dioError = DioException(
        requestOptions: req,
        response: Response(
          requestOptions: req,
          statusCode: 428,
          data: {'message': 'Consent required'},
        ),
        type: DioExceptionType.badResponse,
      );

      final appEx = AppException.fromDio(dioError);
      expect(appEx.statusCode, 428);
      expect(appEx.errorCode, 'POLICY_ACCEPTANCE_REQUIRED');
      expect(appEx.message, 'Consent required');
    });
  });

  group('PolicyConsentNotifier flow', () {
    test(
      'checks pending, accepts sequential policies with MOBILE_SELLER source, handles 409 and offlineBlocked, and resets',
      () async {
        final fakeRepo = _FakePolicyRepository()
          ..pendingQueue = [_tosPending(), _sellerPending()];

        final container = ProviderContainer(
          overrides: [policyRepositoryProvider.overrideWithValue(fakeRepo)],
        );
        addTearDown(container.dispose);

        final notifier = container.read(policyConsentNotifierProvider.notifier);

        // 1. Check pending multi-role policies
        await notifier.checkPendingConsent();
        var state = container.read(policyConsentNotifierProvider);
        expect(state.hasChecked, isTrue);
        expect(state.offlineBlocked, isFalse);
        expect(state.pendingPolicies.length, 2);
        expect(state.currentPending!.policyType, 'TERMS_OF_SERVICE');

        // 2. Accept first policy (TERMS_OF_SERVICE)
        final firstAccepted = await notifier.acceptPendingPolicy(
          policyVersionId: 'ver-tos-2',
        );
        expect(firstAccepted, isTrue);
        expect(fakeRepo.acceptCalls.last.source, 'MOBILE_SELLER');
        expect(fakeRepo.acceptCalls.last.locale, 'vi');

        state = container.read(policyConsentNotifierProvider);
        expect(state.pendingPolicies.length, 1);
        expect(state.currentPending!.policyType, 'SELLER_TERMS');

        // 3. Simulate 409 Conflict on second policy -> refreshes to new version
        fakeRepo.throw409OnNextAccept = true;
        fakeRepo.replacementAfter409 = PolicyAcceptanceStatusModel(
          policyType: 'SELLER_TERMS',
          audience: 'SELLER',
          activePolicyVersionId: 'ver-seller-2',
          activeVersion: '1.2.0',
          activeTitle: 'Điều khoản dành cho Người bán SecondLife',
          requiresAcceptance: true,
          acceptedCurrentVersion: false,
        );
        final conflictResult = await notifier.acceptPendingPolicy(
          policyVersionId: 'ver-seller-1',
        );
        expect(conflictResult, isFalse);
        state = container.read(policyConsentNotifierProvider);
        expect(state.currentPending!.activePolicyVersionId, 'ver-seller-2');
        expect(state.errorMessage, isNotNull);

        // 4. Accept updated second policy
        final secondAccepted = await notifier.acceptPendingPolicy(
          policyVersionId: 'ver-seller-2',
        );
        expect(secondAccepted, isTrue);
        state = container.read(policyConsentNotifierProvider);
        expect(state.pendingPolicies, isEmpty);
        expect(state.requiresBlockingModal, isFalse);

        // 5. Offline failure sets offlineBlocked (never bypasses consent)
        fakeRepo.throwOfflineOnPending = true;
        await notifier.checkPendingConsent(force: true);
        state = container.read(policyConsentNotifierProvider);
        expect(state.offlineBlocked, isTrue);
        expect(state.requiresBlockingModal, isTrue);

        // 6. Reset clears all state
        notifier.reset();
        state = container.read(policyConsentNotifierProvider);
        expect(state.offlineBlocked, isFalse);
        expect(state.pendingPolicies, isEmpty);
        expect(state.hasChecked, isFalse);
      },
    );
  });

  group('PolicyReacceptanceDialog widget tests at 360x800', () {
    testWidgets(
      'enforces unchecked default, disabled button, sequential 1/2 -> 2/2, and zero overflow at 360x800',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final fakeRepo = _FakePolicyRepository()
          ..pendingQueue = [_tosPending(), _sellerPending()]
          ..versionsById = {
            'ver-tos-2': _tosDocV2(),
            'ver-seller-1': _sellerDocV1(),
          };

        var allAcceptedCalled = false;

        final container = ProviderContainer(
          overrides: [policyRepositoryProvider.overrideWithValue(fakeRepo)],
        );
        addTearDown(container.dispose);

        await container
            .read(policyConsentNotifierProvider.notifier)
            .checkPendingConsent();

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              home: Builder(
                builder: (context) => Scaffold(
                  body: Center(
                    child: ElevatedButton(
                      onPressed: () {
                        PolicyReacceptanceDialog.show(
                          context,
                          onAllAccepted: () => allAcceptedCalled = true,
                        );
                      },
                      child: const Text('Open Gate'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.text('Open Gate'));
        await tester.pumpAndSettle();

        // Step 1 / 2 visible with live content & changeSummary
        expect(find.text('1 / 2'), findsOneWidget);
        expect(find.text('Phiên bản 2.0.0'), findsOneWidget);
        expect(find.text('Tất cả người dùng'), findsOneWidget);
        expect(find.text('Tóm tắt thay đổi'), findsOneWidget);
        expect(
          find.textContaining('Nội dung điều khoản chung được tải trực tiếp'),
          findsOneWidget,
        );

        // Checkbox MUST be unchecked by default and button MUST be disabled
        final checkboxStep1 = tester.widget<Checkbox>(find.byType(Checkbox));
        expect(checkboxStep1.value, isFalse);

        final confirmBtnFinder = find.widgetWithText(
          FilledButton,
          'Đồng ý và tiếp tục',
        );
        expect(confirmBtnFinder, findsOneWidget);
        expect(tester.widget<FilledButton>(confirmBtnFinder).onPressed, isNull);

        // Check checkbox -> button becomes enabled
        await tester.tap(find.byType(Checkbox));
        await tester.pumpAndSettle();
        expect(
          tester.widget<FilledButton>(confirmBtnFinder).onPressed,
          isNotNull,
        );

        // Accept policy 1 -> advances to 2 / 2 (SELLER_TERMS)
        await tester.tap(confirmBtnFinder);
        await tester.pumpAndSettle();

        expect(find.text('2 / 2'), findsOneWidget);
        expect(find.text('Phiên bản 1.1.0'), findsOneWidget);
        expect(find.text('Người bán'), findsOneWidget);
        expect(
          find.textContaining('Người bán cam kết mô tả trung thực'),
          findsOneWidget,
        );

        // Checkbox MUST reset to unchecked for step 2
        final checkboxStep2 = tester.widget<Checkbox>(find.byType(Checkbox));
        expect(checkboxStep2.value, isFalse);

        final finalBtnFinder = find.widgetWithText(
          FilledButton,
          'Xác nhận đồng ý',
        );
        expect(finalBtnFinder, findsOneWidget);
        expect(tester.widget<FilledButton>(finalBtnFinder).onPressed, isNull);

        // Check & accept policy 2 -> dialog closes
        await tester.tap(find.byType(Checkbox));
        await tester.pumpAndSettle();
        await tester.tap(finalBtnFinder);
        await tester.pumpAndSettle();

        expect(allAcceptedCalled, isTrue);
        expect(find.byType(PolicyReacceptanceDialog), findsNothing);
        expect(fakeRepo.acceptCalls.length, 2);
        expect(fakeRepo.acceptCalls[0].policyVersionId, 'ver-tos-2');
        expect(fakeRepo.acceptCalls[1].policyVersionId, 'ver-seller-1');
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'shows offline error state with Retry and Logout (zero bypass, zero overflow at 360x800)',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final fakeRepo = _FakePolicyRepository()..throwOfflineOnPending = true;
        var logoutCalled = false;

        final container = ProviderContainer(
          overrides: [policyRepositoryProvider.overrideWithValue(fakeRepo)],
        );
        addTearDown(container.dispose);

        await container
            .read(policyConsentNotifierProvider.notifier)
            .checkPendingConsent();

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp(
              home: Scaffold(
                body: PolicyReacceptanceDialog(
                  onLogout: () async => logoutCalled = true,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.text('Không thể xác minh điều khoản bắt buộc'),
          findsOneWidget,
        );
        expect(find.text('Thử lại'), findsOneWidget);
        expect(find.text('Đăng xuất'), findsOneWidget);
        expect(find.byType(Checkbox), findsNothing);

        // Tap Logout triggers logout callback
        await tester.tap(find.text('Đăng xuất'));
        await tester.pumpAndSettle();
        expect(logoutCalled, isTrue);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('TermsOfServiceScreen enhancements', () {
    testWidgets(
      'displays accepted version/timestamp badge and version history switcher at 360x800',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final v2 = _tosDocV2();
        final v1 = _tosDocV1();

        final fakeRepo = _FakePolicyRepository()
          ..currentByType = {'TERMS_OF_SERVICE': v2}
          ..versionsById = {'ver-tos-2': v2, 'ver-tos-1': v1}
          ..historyByType = {
            'TERMS_OF_SERVICE': [v2, v1],
          }
          ..acceptanceStatusByType = {
            'TERMS_OF_SERVICE': PolicyAcceptanceStatusModel(
              policyType: 'TERMS_OF_SERVICE',
              audience: 'ALL_USERS',
              activePolicyVersionId: 'ver-tos-2',
              activeVersion: '2.0.0',
              activeTitle: v2.title,
              requiresAcceptance: false,
              acceptedCurrentVersion: true,
              acceptedAt: DateTime(2026, 11, 20, 14, 30),
            ),
          };

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              policyRepositoryProvider.overrideWithValue(fakeRepo),
              authNotifierProvider.overrideWith(
                () => _StubAuthNotifier(
                  AuthState(
                    status: AuthStatus.authenticated,
                    user: UserModel(
                      id: 'u-1',
                      email: 'seller@secondlife.vn',
                      fullName: 'Seller Test',
                      accountStatus: 'ACTIVE',
                      emailVerified: true,
                      roles: const ['BUYER', 'SELLER'],
                      permissions: const [],
                    ),
                  ),
                ),
              ),
            ],
            child: const MaterialApp(home: TermsOfServiceScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Phiên bản 2.0.0'), findsOneWidget);
        expect(
          find.textContaining('Bạn đã đồng ý phiên bản 2.0.0 vào lúc 20/11/2026'),
          findsOneWidget,
        );
        expect(find.text('Lịch sử phiên bản (2)'), findsOneWidget);
        expect(find.text('v2.0.0 (Hiện hành)'), findsOneWidget);
        expect(find.text('v1.0.0'), findsOneWidget);

        // Switch to historical version 1.0.0
        await tester.tap(find.text('v1.0.0'));
        await tester.pumpAndSettle();

        expect(find.text('Phiên bản 1.0.0'), findsOneWidget);
        expect(
          find.textContaining('Nội dung phiên bản lịch sử 1.0.0'),
          findsOneWidget,
        );
        expect(find.text('Bản hiện hành'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('Seller Onboarding SELLER_TERMS integration (ShopInfoStep)', () {
    testWidgets(
      'displays unchecked SELLER_TERMS checkbox and calls acceptPolicy(context: SELLER_ONBOARDING) on submit',
      (tester) async {
        tester.view.physicalSize = const Size(360, 800);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final sellerDoc = _sellerDocV1();
        final fakeRepo = _FakePolicyRepository()
          ..currentByType = {'SELLER_TERMS': sellerDoc}
          ..versionsById = {'ver-seller-1': sellerDoc}
          ..acceptanceStatusByType = {
            'SELLER_TERMS': _sellerPending(),
          };

        final onboardingStub = _StubOnboardingNotifier(
          OnboardingFlowState(
            step: 0,
            onboarding: SellerOnboardingModel(
              shopName: 'Shop Gia Dụng Xanh',
              email: 'shop@secondlife.vn',
              phone: '0912345678',
              emailVerified: true,
              canStartEkyc: false,
              nextStep: 'SHOP_INFORMATION',
              pickupAddress: PickupAddressModel(
                name: 'Nguyễn Văn Bán',
                phone: '0912345678',
                address: 'Quận 1, TP.HCM',
                latitude: 10.7769,
                longitude: 106.7009,
              ),
            ),
          ),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              policyRepositoryProvider.overrideWithValue(fakeRepo),
              onboardingNotifierProvider.overrideWith(() => onboardingStub),
              authNotifierProvider.overrideWith(
                () => _StubAuthNotifier(
                  AuthState(
                    status: AuthStatus.authenticated,
                    user: UserModel(
                      id: 'buyer-1',
                      email: 'buyer@secondlife.vn',
                      fullName: 'Nguyễn Văn Bán',
                      accountStatus: 'ACTIVE',
                      emailVerified: true,
                      roles: const ['BUYER'],
                      permissions: const [],
                    ),
                  ),
                ),
              ),
            ],
            child: const MaterialApp(home: Scaffold(body: ShopInfoStep())),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Điều khoản dành cho Người bán'), findsOneWidget);
        expect(find.text('v1.1.0'), findsOneWidget);
        final checkbox = tester.widget<Checkbox>(find.byType(Checkbox));
        expect(checkbox.value, isFalse);

        // Submit without checking -> blocked, no acceptPolicy or saveShopInfo call
        final submitBtn = find.text('Lưu & Tiếp tục xác thực');
        await tester.ensureVisible(submitBtn);
        await tester.tap(submitBtn);
        await tester.pumpAndSettle();

        expect(fakeRepo.acceptCalls, isEmpty);
        expect(onboardingStub.saveShopInfoCalls, 0);
        expect(
          find.textContaining('cần xác nhận đồng ý với Điều khoản dành cho Người bán'),
          findsOneWidget,
        );

        // Check checkbox and submit -> calls acceptPolicy with SELLER_ONBOARDING, then saveShopInfo
        await tester.ensureVisible(find.byType(Checkbox));
        await tester.tap(find.byType(Checkbox));
        await tester.pumpAndSettle();

        await tester.ensureVisible(submitBtn);
        await tester.tap(submitBtn);
        await tester.pumpAndSettle();

        expect(fakeRepo.acceptCalls.length, 1);
        expect(fakeRepo.acceptCalls.first.policyVersionId, 'ver-seller-1');
        expect(fakeRepo.acceptCalls.first.source, 'MOBILE_SELLER');
        expect(fakeRepo.acceptCalls.first.context, 'SELLER_ONBOARDING');
        expect(onboardingStub.saveShopInfoCalls, 1);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'gracefully falls back without inventing fake text when SELLER_TERMS returns 404',
      (tester) async {
        final fakeRepo = _FakePolicyRepository(); // No SELLER_TERMS -> 404
        final onboardingStub = _StubOnboardingNotifier(
          const OnboardingFlowState(step: 0),
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              policyRepositoryProvider.overrideWithValue(fakeRepo),
              onboardingNotifierProvider.overrideWith(() => onboardingStub),
              authNotifierProvider.overrideWith(
                () => _StubAuthNotifier(
                  AuthState(
                    status: AuthStatus.authenticated,
                    user: UserModel(
                      id: 'buyer-2',
                      email: 'buyer2@secondlife.vn',
                      fullName: 'Buyer Two',
                      accountStatus: 'ACTIVE',
                      emailVerified: true,
                      roles: const ['BUYER'],
                      permissions: const [],
                    ),
                  ),
                ),
              ),
            ],
            child: const MaterialApp(home: Scaffold(body: ShopInfoStep())),
          ),
        );
        await tester.pumpAndSettle();

        // No fake SELLER_TERMS card rendered, and fallback checked pending policies
        expect(find.text('Điều khoản dành cho Người bán'), findsNothing);
        expect(find.byType(Checkbox), findsNothing);
        expect(fakeRepo.pendingCallCount, greaterThanOrEqualTo(1));
      },
    );
  });
}
