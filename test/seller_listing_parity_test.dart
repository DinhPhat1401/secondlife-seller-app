import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:secondlife_app_seller/core/network/api_client.dart';
import 'package:secondlife_app_seller/core/network/error_handler.dart';
import 'package:secondlife_app_seller/features/catalog/domain/catalog_models.dart';
import 'package:secondlife_app_seller/features/listings/data/post_repository.dart';
import 'package:secondlife_app_seller/features/listings/domain/post_models.dart';
import 'package:secondlife_app_seller/features/listings/presentation/create_listing_providers.dart';
import 'package:secondlife_app_seller/features/listings/presentation/seller_listings_providers.dart';
import 'package:secondlife_app_seller/features/listings/presentation/screens/edit_listing_draft_screen.dart';
import 'package:secondlife_app_seller/features/listings/presentation/screens/seller_listings_screen.dart';
import 'package:secondlife_app_seller/features/listings/presentation/screens/steps/step2_ai_chat.dart';
import 'package:secondlife_app_seller/features/listings/presentation/screens/steps/step3_accept_description.dart';
import 'package:secondlife_app_seller/features/listings/presentation/screens/steps/step4_ai_pricing.dart';
import 'package:secondlife_app_seller/features/listings/presentation/screens/steps/step5_review_submit.dart';
import 'package:secondlife_app_seller/features/listings/presentation/widgets/vnd_currency_formatter.dart';

class _ParityFakePostRepository extends PostRepository {
  _ParityFakePostRepository() : super(client: ApiClient());

  final List<String> calls = [];
  String? lastInitMode;
  Map<String, dynamic>? lastDraftPayload;
  Map<String, dynamic>? lastShippingPayload;
  Map<String, dynamic>? lastSubmitResponse;
  bool failMyPosts = false;
  Map<String, dynamic>? postDetailOverride;

  @override
  Future<ShippingVehicleCatalogModel> getShippingVehicles({
    double? latitude,
    double? longitude,
  }) async {
    calls.add('getShippingVehicles');
    return const ShippingVehicleCatalogModel(
      provider: 'LALAMOVE',
      minDimensionCm: 1,
      allowLengthWidthSwap: true,
      keepUpright: true,
      cityName: 'Hồ Chí Minh',
      vehicles: [
        ShippingVehicleLimitModel(
          serviceType: 'MOTORCYCLE',
          description: 'Xe máy',
          minWeightGram: 1,
          maxWeightGram: 30000,
          maxLengthCm: 40,
          maxWidthCm: 40,
          maxHeightCm: 50,
        ),
        ShippingVehicleLimitModel(
          serviceType: 'VAN',
          description: 'Xe tải nhỏ 500kg',
          minWeightGram: 1,
          maxWeightGram: 500000,
          maxLengthCm: 170,
          maxWidthCm: 120,
          maxHeightCm: 120,
        ),
      ],
    );
  }

  @override
  Future<({double latitude, double longitude})?>
      getPickupAddressCoordinates() async => null;

  @override
  Future<PostInitResponseModel> initPost({
    required List<File> photos,
    String? categoryId,
    String? itemId,
    String? brand,
    String? mode,
    int? shippingWeight,
    int? shippingLength,
    int? shippingWidth,
    int? shippingHeight,
  }) async {
    calls.add('initPost');
    lastInitMode = mode;
    return const PostInitResponseModel(
      postId: 'post-new-1',
      aiSessionId: '',
      initialMessage: '',
      suggestedQuestions: [],
    );
  }

  @override
  Future<void> updateDraft({
    required String postId,
    required Map<String, dynamic> data,
  }) async {
    calls.add('updateDraft');
    lastDraftPayload = Map<String, dynamic>.from(data);
  }

  @override
  Future<void> updateShippingPackage({
    required String postId,
    required int weightGrams,
    required int lengthCm,
    required int widthCm,
    required int heightCm,
  }) async {
    calls.add('updateShippingPackage');
    lastShippingPayload = ShippingPackageModel(
      weightGrams: weightGrams,
      lengthCm: lengthCm,
      widthCm: widthCm,
      heightCm: heightCm,
    ).toShippingParcelJson();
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
  Future<PostSubmitResponseModel> submitPost({
    required String postId,
    required Map<String, dynamic> data,
  }) async {
    calls.add('submitPost');
    return PostSubmitResponseModel.fromJson(
      lastSubmitResponse ??
          {
            'postId': postId,
            'status': 'ACTIVE',
            'message': 'Đăng bán thành công',
          },
    );
  }

  @override
  Future<AiPriceEstimationModel> estimatePrice({required String postId}) async {
    throw AppException(message: 'Chưa đủ thông tin để định giá', statusCode: 422);
  }

  @override
  Future<List<AiPriceEstimationModel>> getAiPriceEstimationHistory(
    String postId,
  ) async {
    calls.add('getAiPriceEstimationHistory');
    return const [
      AiPriceEstimationModel(
        estimatedPrice: 1250000,
        priceMin: 1100000,
        priceMax: 1400000,
        confidence: 0.9,
      ),
    ];
  }

  @override
  Future<Map<String, dynamic>> getMyPostDetail(String postId) async {
    calls.add('getMyPostDetail');
    return postDetailOverride ??
        {
          'id': postId,
          'status': 'ACTIVE',
          'title': 'Máy lọc không khí Sharp',
          'description': 'Đang bán',
          'listingCreditCharged': true,
          'sellerActions': {
            'editContent': false,
            'updateShippingPackage': true,
            'reclassifyItem': true,
            'deleteDraft': false,
          },
        };
  }

  @override
  Future<List<SellerListingItemModel>> getMyPosts({
    int page = 0,
    int size = 50,
    String? status,
  }) async {
    calls.add('getMyPosts');
    if (failMyPosts) {
      throw AppException(message: 'Mất kết nối máy chủ danh sách tin đăng');
    }
    return const [];
  }

  @override
  Future<HighValuePolicyModel> getHighValuePolicy() async {
    return const HighValuePolicyModel(thresholdPrice: 5000000, currency: 'VND');
  }
}

void main() {
  test('Incomplete valuation keeps the seller price and allows editing details', () async {
    final container = ProviderContainer(overrides: [
      postRepositoryProvider.overrideWithValue(_ParityFakePostRepository()),
    ]);
    addTearDown(container.dispose);
    final notifier = container.read(createListingNotifierProvider.notifier);
    notifier.updateBasicSpecs(categoryId: 'cat-1', itemId: 'item-1', brand: 'Electrolux');
    notifier.setPhotos([File('1.jpg'), File('2.jpg'), File('3.jpg')]);
    notifier.setPurchaseTimeNote('2024-05-01');
    expect(await notifier.initPost(mode: 'manual'), isTrue);
    notifier.setDescription('Máy giặt có vết trầy bên hông.');
    notifier.setUserPrice(1500000);
    expect(await notifier.estimatePrice(), isFalse);
    final result = container.read(createListingNotifierProvider);
    expect(result.needsValuationDetails, isTrue);
    expect(result.priceEstimation, isNull);
    expect(result.userPriceVnd, 1500000);
    notifier.goToStep(1);
    expect(container.read(createListingNotifierProvider).description, contains('vết trầy'));
  });

  group('ISS-01 & ISS-06: ShippingParcel DTO, decimal parser & Lalamove catalog', () {
    test('ShippingPackageModel.toShippingParcelJson emits exact Backend keys', () {
      const pkg = ShippingPackageModel(
        weightGrams: 3500,
        lengthCm: 40,
        widthCm: 30,
        heightCm: 25,
      );
      expect(pkg.toShippingParcelJson(), {
        'weight': 3500,
        'length': 40,
        'width': 30,
        'height': 25,
      });
    });

    test('parseParcelBaseInteger supports both comma and dot decimals', () {
      expect(parseParcelBaseInteger('3,5', 3), 3500);
      expect(parseParcelBaseInteger('3.5', 3), 3500);
      expect(parseParcelBaseInteger('0,25', 2), 25);
      expect(parseParcelBaseInteger('0', 0), isNull);
      expect(parseParcelBaseInteger('-5', 0), isNull);
      expect(parseParcelBaseInteger('1.2345', 3), isNull);
      expect(formatParcelFromBaseInteger(3500, 3), '3.5');
      expect(formatParcelFromBaseInteger(40, 2), '0.4');
    });

    test('ShippingVehicleCatalogModel validates L >= W and fits Lalamove limits', () {
      final catalog = ShippingVehicleCatalogModel.fromJson({
        'provider': 'LALAMOVE',
        'minDimensionCm': 1,
        'allowLengthWidthSwap': true,
        'keepUpright': true,
        'cities': [
          {
            'name': 'Hồ Chí Minh',
            'vehicles': [
              {
                'serviceType': 'MOTORCYCLE',
                'description': 'Xe máy',
                'minWeightGram': 1,
                'maxWeightGram': 30000,
                'maxLengthCm': 40,
                'maxWidthCm': 40,
                'maxHeightCm': 50,
              },
              {
                'serviceType': 'VAN',
                'description': 'Xe van',
                'minWeightGram': 1,
                'maxWeightGram': 500000,
                'maxLengthCm': 170,
                'maxWidthCm': 120,
                'maxHeightCm': 120,
              },
            ],
          },
        ],
      });

      const validBike = ShippingPackageModel(
        weightGrams: 5000,
        lengthCm: 35,
        widthCm: 25,
        heightCm: 30,
      );
      expect(catalog.isValidParcel(validBike), isTrue);
      expect(catalog.suggestVehicle(validBike)?.serviceType, 'MOTORCYCLE');

      const invalidLengthLessThanWidth = ShippingPackageModel(
        weightGrams: 5000,
        lengthCm: 20,
        widthCm: 30,
        heightCm: 20,
      );
      expect(catalog.isValidParcel(invalidLengthLessThanWidth), isFalse);
      expect(catalog.fittingVehicles(invalidLengthLessThanWidth), isEmpty);

      const oversized = ShippingPackageModel(
        weightGrams: 600000,
        lengthCm: 200,
        widthCm: 150,
        heightCm: 150,
      );
      expect(catalog.fittingVehicles(oversized), isEmpty);
    });
  });

  group('ISS-04 & ISS-08: VND currency formatter & original price tag', () {
    test('VndCurrencyInputFormatter formats thousands and parses exact integer', () {
      const formatter = VndCurrencyInputFormatter();
      final formatted = formatter.formatEditUpdate(
        const TextEditingValue(text: ''),
        const TextEditingValue(text: '850000'),
      );
      expect(formatted.text, '850.000');
      expect(parseVndDigits('850.000'), 850000.0);
      expect(parseVndDigits('1.000.000.000'), 1000000000.0);
      expect(formatVndInput(1250000), '1.250.000');
    });

    test('attach/extract/strip original price HTML comment tag matches Web FE', () {
      final attached = attachOriginalPriceTag('Mô tả máy còn mới', 4500000);
      expect(attached, 'Mô tả máy còn mới\n<!--sl_orig_price:4500000-->');
      expect(extractOriginalPriceFromDescription(attached), 4500000.0);
      expect(stripOriginalPriceTag(attached), 'Mô tả máy còn mới');
    });
  });

  group('ISS-07 & ISS-11: Catalog selectable flag & ErrorHandler parity', () {
    test('ItemModel respects selectable flag and defaults true when omitted', () {
      final selectableItem = ItemModel.fromJson({
        'id': 'i-1',
        'categoryId': 'c-1',
        'name': 'Nồi cơm điện',
        'selectable': true,
      });
      final legacyItem = ItemModel.fromJson({
        'id': 'i-2',
        'categoryId': 'c-1',
        'name': 'Mục cũ không còn chọn được',
        'selectable': false,
      });
      expect(selectableItem.selectable, isTrue);
      expect(legacyItem.selectable, isFalse);
    });

    test('AppException.fromDio maps 413, 422, 503, AI_CHAT_CREDIT_EXHAUSTED', () {
      DioException makeError(int status, dynamic data) => DioException(
        requestOptions: RequestOptions(path: '/api/v1/posts/init'),
        response: Response(
          requestOptions: RequestOptions(path: '/api/v1/posts/init'),
          statusCode: status,
          data: data,
        ),
        type: DioExceptionType.badResponse,
      );

      final err413 = AppException.fromDio(makeError(413, null));
      expect(err413.statusCode, 413);
      expect(err413.message, contains('Dung lượng ảnh'));

      final err422 = AppException.fromDio(makeError(422, null));
      expect(err422.statusCode, 422);
      expect(err422.message, contains('Lalamove'));

      final err503 = AppException.fromDio(makeError(503, null));
      expect(err503.statusCode, 503);
      expect(err503.message, contains('tạm bận'));

      final errCredit = AppException.fromDio(
        makeError(400, {'errorCode': 'AI_CHAT_CREDIT_EXHAUSTED'}),
      );
      expect(errCredit.errorCode, 'AI_CHAT_CREDIT_EXHAUSTED');
      expect(errCredit.message, contains('hết lượt trợ lý AI'));
    });
  });

  group('ISS-02, ISS-03, ISS-05, ISS-10: CreateListingNotifier parity flows', () {
    test('Manual init (mode=manual), saveDraft itemCondition & price, skipValuation validation, submitPost sync & REJECTED handling', () async {
      final repo = _ParityFakePostRepository();
      final container = ProviderContainer(
        overrides: [postRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);

      final notifier = container.read(createListingNotifierProvider.notifier);
      // Let microtask vehicle catalog finish
      await Future<void>.delayed(const Duration(milliseconds: 20));

      notifier.updateBasicSpecs(
        categoryId: 'cat-1',
        itemId: 'item-1',
        brand: 'Panasonic',
      );
      notifier.setPurchaseTimeNote('2024-05-01');
      notifier.setPurchasePrice(3000000);
      notifier.setPhotos([File('/tmp/1.jpg'), File('/tmp/2.jpg'), File('/tmp/3.jpg')]);

      final initOk = await notifier.initPost(mode: 'manual');
      expect(initOk, isTrue);
      expect(repo.lastInitMode, 'manual');
      expect(container.read(createListingNotifierProvider).step, 1);
      expect(container.read(createListingNotifierProvider).initMode, 'manual');

      // Step 2: validation blocks description < 10 chars
      notifier.setTitle('Nồi chiên không dầu Panasonic 6L');
      notifier.setDescription('Ngắn');
      expect(await notifier.saveAndProceedToAccept(), isFalse);
      expect(
        container.read(createListingNotifierProvider).errorMessage,
        contains('10 ký tự'),
      );

      // Valid Step 2 data advances to Step 3 and sends exact UpdateDraftRequest keys
      notifier.setDescription(
        'Máy còn rất mới, hoạt động ổn định, đủ khay chiên và hộp.',
      );
      notifier.setShippingPackage(
        const ShippingPackageModel(
          weightGrams: 3500,
          lengthCm: 35,
          widthCm: 30,
          heightCm: 32,
        ),
      );
      expect(await notifier.saveAndProceedToAccept(), isTrue);
      expect(repo.lastDraftPayload?['itemCondition'], 'USED_GOOD');
      expect(repo.lastDraftPayload?.containsKey('conditionGrade'), isFalse);
      expect(
        repo.lastDraftPayload?['description'],
        contains('<!--sl_orig_price:3000000-->'),
      );
      expect(container.read(createListingNotifierProvider).step, 2);

      // Step 3: skipValuation=true blocks missing/invalid price
      expect(await notifier.acceptDescription(skipValuation: true), isFalse);
      expect(
        container.read(createListingNotifierProvider).errorMessage,
        contains('1.000đ'),
      );

      // Valid manual price in Step 3 jumps straight to Step 5 (index 4)
      notifier.setUserPrice(1500000);
      expect(await notifier.acceptDescription(skipValuation: true), isTrue);
      expect(container.read(createListingNotifierProvider).step, 4);

      // Step 5: REJECTED response keeps isSubmitted=false and surfaces reviewReason
      repo.lastSubmitResponse = {
        'postId': 'post-new-1',
        'status': 'REJECTED',
        'message': 'Tin bị từ chối bởi kiểm duyệt',
        'reviewReason': 'Ảnh sản phẩm bị mờ tem thông số',
      };
      final submitOk = await notifier.submitPost();
      expect(submitOk, isFalse);
      expect(repo.calls, contains('updateShippingPackage'));
      expect(repo.lastShippingPayload, {
        'weight': 3500,
        'length': 35,
        'width': 30,
        'height': 32,
      });
      final finalState = container.read(createListingNotifierProvider);
      expect(finalState.isSubmitted, isFalse);
      expect(finalState.submitResponse?.isRejected, isTrue);
      expect(
        finalState.submitResponse?.reviewReason,
        'Ảnh sản phẩm bị mờ tem thông số',
      );
    });
  });

  group('ISS-11 & ISS-12: Edit lock, SellerListings error state & Mobile responsive checks', () {
    testWidgets('EditListingDraftScreen locks editing when sellerActions.editContent is false', (
      tester,
    ) async {
      final repo = _ParityFakePostRepository();
      final router = GoRouter(
        initialLocation: '/edit',
        routes: [
          GoRoute(
            path: '/edit',
            builder: (_, _) => const EditListingDraftScreen(postId: 'post-active-1'),
          ),
        ],
      );
      addTearDown(router.dispose);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [postRepositoryProvider.overrideWithValue(repo)],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.textContaining('khóa chỉnh sửa nội dung'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('SellerListingsScreen renders error banner and retry on load failure', (
      tester,
    ) async {
      final repo = _ParityFakePostRepository()..failMyPosts = true;
      final container = ProviderContainer(
        overrides: [postRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: SellerListingsScreen()),
        ),
      );
      await container
          .read(sellerListingsNotifierProvider.notifier)
          .loadListings();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(
        find.textContaining('Không thể tải danh sách tin đăng'),
        findsOneWidget,
      );
      expect(find.text('Thử lại'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Steps 2, 3 (manual price), 4, and 5 (REJECTED banner) render with zero overflow at 360x800 and 390x844', (
      tester,
    ) async {
      const sizes = [Size(360, 800), Size(390, 844)];
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      for (final size in sizes) {
        tester.view.physicalSize = size;
        final repo = _ParityFakePostRepository();

        // Step 2
        await tester.pumpWidget(
          ProviderScope(
            overrides: [postRepositoryProvider.overrideWithValue(repo)],
            child: const MaterialApp(home: Scaffold(body: Step2AiChat())),
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.takeException(), isNull, reason: 'Step2 @ $size');

        // Step 3 + toggle manual price
        await tester.pumpWidget(
          ProviderScope(
            overrides: [postRepositoryProvider.overrideWithValue(repo)],
            child: const MaterialApp(
              home: Scaffold(body: Step3AcceptDescription()),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));
        await tester.ensureVisible(
          find.text('Tự nhập giá bán (Bỏ qua định giá AI)'),
        );
        await tester.tap(find.text('Tự nhập giá bán (Bỏ qua định giá AI)'));
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text('Nhập giá bán mong muốn (VNĐ) *'), findsOneWidget);
        expect(tester.takeException(), isNull, reason: 'Step3 @ $size');

        // Step 4
        await tester.pumpWidget(
          ProviderScope(
            overrides: [postRepositoryProvider.overrideWithValue(repo)],
            child: const MaterialApp(home: Scaffold(body: Step4AiPricing())),
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));
        expect(find.text('Giá Bán Mong Muốn Của Bạn (VNĐ) *'), findsOneWidget);
        expect(tester.takeException(), isNull, reason: 'Step4 @ $size');

        // Step 5
        await tester.pumpWidget(
          ProviderScope(
            overrides: [postRepositoryProvider.overrideWithValue(repo)],
            child: const MaterialApp(home: Scaffold(body: Step5ReviewSubmit())),
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.takeException(), isNull, reason: 'Step5 @ $size');

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
      }
    });
  });
}
