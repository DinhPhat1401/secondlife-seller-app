import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:secondlife_app_seller/core/network/api_client.dart';
import 'package:secondlife_app_seller/features/auth/presentation/password_recovery_screen.dart';
import 'package:secondlife_app_seller/features/listings/data/post_repository.dart';
import 'package:secondlife_app_seller/features/listings/presentation/create_listing_providers.dart';
import 'package:secondlife_app_seller/features/listings/presentation/screens/create_listing_wizard_screen.dart';
import 'package:secondlife_app_seller/features/listings/presentation/screens/edit_listing_draft_screen.dart';

class FakePostRepository extends PostRepository {
  FakePostRepository() : super(client: ApiClient());
  final List<String> calls = [];
  Map<String, dynamic>? updatedDraft;
  bool failDraftQuestionTemplate = false;

  @override
  Future<Map<String, dynamic>> getMyPostDetail(String postId) async => {
    'id': postId,
    'status': 'DRAFT',
    'title': 'Máy lọc không khí',
    'description': 'Mô tả draft',
    'categoryId': 'category-1',
    'itemId': 'item-1',
    'itemCondition': 'USED_GOOD',
    'price': 1200000,
    'shippingWeight': 3000,
    'shippingLength': 40,
    'shippingWidth': 30,
    'shippingHeight': 50,
    'imageUrls': <String>['https://example.test/draft-image.jpg'],
  };

  @override
  Future<void> updateDraft({
    required String postId,
    required Map<String, dynamic> data,
  }) async {
    calls.add('updateDraft');
    updatedDraft = data;
  }

  @override
  Future<Map<String, dynamic>> acceptDescription({
    required String postId,
    String? description,
  }) async {
    calls.add('acceptDescription');
    return {'id': postId, 'description': description};
  }

  @override
  Future<String> getDraftQuestionTemplate(String postId) async {
    calls.add('getDraftQuestionTemplate');
    if (failDraftQuestionTemplate) {
      throw StateError('template unavailable');
    }
    return 'Câu hỏi mô tả sản phẩm';
  }

  @override
  Future<({String? sessionId, String reply})> sendAiChat({
    String? sessionId,
    String? postId,
    required String message,
  }) async {
    calls.add('sendAiChat');
    return (sessionId: 'session-1', reply: 'Đã khôi phục phiên nháp');
  }
}

GoRouter _draftRouter() => GoRouter(
  initialLocation: '/create-listing/post-1/edit',
  routes: [
    GoRoute(
      path: '/create-listing/:productId/edit',
      builder: (context, state) =>
          EditListingDraftScreen(postId: state.pathParameters['productId']!),
    ),
    GoRoute(
      path: '/create-listing',
      builder: (context, state) => const CreateListingWizardScreen(),
    ),
  ],
);

void main() {
  testWidgets('Seller password recovery presents all reset fields', (
    tester,
  ) async {
    await tester.pumpWidget(
      const ProviderScope(child: MaterialApp(home: PasswordRecoveryScreen())),
    );

    expect(find.text('Địa chỉ Email tài khoản *'), findsOneWidget);
    expect(find.text('Mã xác thực OTP (6 chữ số) *'), findsOneWidget);
    expect(find.text('Mật khẩu mới *'), findsOneWidget);
    expect(find.text('Nhập lại mật khẩu mới *'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Seller draft editor lays out at the target viewports', (
    tester,
  ) async {
    const viewports = <Size>[
      Size(360, 800),
      Size(390, 844),
      Size(600, 900),
      Size(768, 1024),
      Size(1024, 768),
      Size(1366, 768),
      Size(1440, 900),
      Size(1920, 1080),
    ];
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    for (final viewport in viewports) {
      final router = _draftRouter();
      tester.view.physicalSize = viewport;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            postRepositoryProvider.overrideWithValue(FakePostRepository()),
          ],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pump();
      for (var frame = 0; frame < 10; frame++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.byType(CreateListingWizardScreen), findsOneWidget);
      expect(find.text('Chỉnh sửa tin đăng'), findsOneWidget);
      final exception = tester.takeException();
      expect(exception, isNull, reason: 'Viewport $viewport');

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      router.dispose();
    }
  });

  testWidgets(
    'Seller draft restores its AI session before opening the wizard',
    (tester) async {
      final repository = FakePostRepository();
      final router = _draftRouter();
      addTearDown(router.dispose);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [postRepositoryProvider.overrideWithValue(repository)],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pump();
      for (var frame = 0; frame < 10; frame++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.byType(CreateListingWizardScreen), findsOneWidget);
      expect(tester.takeException(), isNull);
      expect(repository.calls, ['getDraftQuestionTemplate', 'sendAiChat']);
      expect(find.text('Trợ Lý AI Phỏng Vấn (-1 Credit)'), findsOneWidget);
    },
  );

  testWidgets('Seller draft stays on screen when AI session restore fails', (
    tester,
  ) async {
    final repository = FakePostRepository()..failDraftQuestionTemplate = true;
    final router = _draftRouter();
    addTearDown(router.dispose);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [postRepositoryProvider.overrideWithValue(repository)],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.byType(EditListingDraftScreen), findsOneWidget);
    expect(find.byType(CreateListingWizardScreen), findsNothing);
    expect(find.textContaining('template unavailable'), findsOneWidget);
    expect(find.text('Thử lại'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
