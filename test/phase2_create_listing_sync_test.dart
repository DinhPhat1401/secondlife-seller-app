import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:secondlife_app_seller/core/network/api_client.dart';
import 'package:secondlife_app_seller/core/network/api_endpoints.dart';
import 'package:secondlife_app_seller/core/network/api_response.dart';
import 'package:secondlife_app_seller/features/catalog/domain/catalog_models.dart';
import 'package:secondlife_app_seller/features/catalog/presentation/catalog_providers.dart';
import 'package:secondlife_app_seller/features/credits/presentation/credit_providers.dart';
import 'package:secondlife_app_seller/features/listings/data/post_repository.dart';
import 'package:secondlife_app_seller/features/listings/domain/post_models.dart';
import 'package:secondlife_app_seller/features/listings/presentation/create_listing_providers.dart';
import 'package:secondlife_app_seller/features/listings/presentation/screens/steps/step1_photos_init.dart';
import 'package:secondlife_app_seller/features/listings/presentation/screens/steps/step2_ai_chat.dart';

class _CapturingApiClient extends ApiClient {
  FormData? lastFormData;
  String? lastPostPath;
  Map<String, dynamic>? lastGetQuery;

  @override
  Future<ApiResponse<T>> post<T>(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
    T Function(dynamic json)? fromJsonT,
  }) async {
    lastPostPath = path;
    if (data is FormData) {
      lastFormData = data;
    }
    return ApiResponse<T>(
      success: true,
      message: '',
      data: <String, dynamic>{
        'data': {
          'postId': 'post-init-123',
          'aiSessionId': 'session-123',
          'initialMessage': '',
          'suggestedQuestions': const <String>[],
        },
      } as T,
    );
  }

  @override
  Future<ApiResponse<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    T Function(dynamic json)? fromJsonT,
  }) async {
    lastGetQuery = queryParameters;
    if (path == ApiEndpoints.shippingPickupAddress) {
      return ApiResponse<T>(
        success: true,
        message: '',
        data: <String, dynamic>{
          'data': {'latitude': 10.776889, 'longitude': 106.700806},
        } as T,
      );
    }
    return ApiResponse<T>(
      success: true,
      message: '',
      data: <String, dynamic>{} as T,
    );
  }
}

class _Phase2FakePostRepository extends PostRepository {
  _Phase2FakePostRepository() : super(client: ApiClient());

  double? lastVehiclesLat;
  double? lastVehiclesLng;
  ({double latitude, double longitude})? pickupCoords;
  Map<String, dynamic>? lastInitArgs;
  String? lastFinalizeMessage;

  @override
  Future<({double latitude, double longitude})?>
      getPickupAddressCoordinates() async => pickupCoords;

  @override
  Future<ShippingVehicleCatalogModel> getShippingVehicles({
    double? latitude,
    double? longitude,
  }) async {
    lastVehiclesLat = latitude;
    lastVehiclesLng = longitude;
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
          description: 'Xe Van 500kg',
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
  Future<HighValuePolicyModel> getHighValuePolicy() async =>
      const HighValuePolicyModel(thresholdPrice: 5000000, currency: 'VND');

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
    lastInitArgs = {
      'categoryId': categoryId,
      'itemId': itemId,
      'brand': brand,
      'mode': mode,
      'shippingWeight': shippingWeight,
      'shippingLength': shippingLength,
      'shippingWidth': shippingWidth,
      'shippingHeight': shippingHeight,
    };
    return const PostInitResponseModel(
      postId: 'post-phase2-1',
      aiSessionId: 'session-phase2-1',
      initialMessage: '',
      suggestedQuestions: [],
    );
  }

  @override
  Future<PostFinalizeResponseModel> finalizeChat({
    required String sessionId,
    String? message,
  }) async {
    lastFinalizeMessage = message;
    return const PostFinalizeResponseModel(
      title: 'Nồi chiên không dầu Panasonic',
      description: 'Mô tả sản phẩm hoàn chỉnh từ AI.',
    );
  }
}

class _NoopCreditNotifier extends CreditNotifier {
  @override
  CreditState build() => const CreditState();

  @override
  Future<void> loadInitialData() async {}
}

void main() {
  group('Phase 2: ApplianceCondition 4-level parity', () {
    test('supports NEW, LIKE_NEW, USED_GOOD, USED_FAIR codes and Vietnamese labels', () {
      expect(ApplianceCondition.values.length, 4);
      expect(ApplianceCondition.fromCode('NEW'), ApplianceCondition.brandNew);
      expect(ApplianceCondition.fromCode('new'), ApplianceCondition.brandNew);
      expect(ApplianceCondition.brandNew.code, 'NEW');
      expect(
        ApplianceCondition.brandNew.label,
        'Mới 100% (chưa sử dụng)',
      );
      expect(ApplianceCondition.fromCode('LIKE_NEW'), ApplianceCondition.likeNew);
      expect(ApplianceCondition.fromCode('USED_GOOD'), ApplianceCondition.usedGood);
      expect(ApplianceCondition.fromCode('USED_FAIR'), ApplianceCondition.usedFair);
      expect(ApplianceCondition.fromCode('UNKNOWN'), ApplianceCondition.usedGood);
    });
  });

  group('Phase 2: PostRepository.initPost payload parity', () {
    test('includes shippingWeight/Length/Width/Height and excludes itemCondition/model', () async {
      final tempDir = await Directory.systemTemp.createTemp('sl_phase2_');
      addTearDown(() => tempDir.delete(recursive: true));
      final photoFile = File('${tempDir.path}/sample.jpg')
        ..writeAsBytesSync([0xFF, 0xD8, 0xFF, 0xD9]);

      final client = _CapturingApiClient();
      final repo = PostRepository(client: client);

      await repo.initPost(
        photos: [photoFile],
        categoryId: 'cat-1',
        itemId: 'item-1',
        brand: 'Panasonic',
        mode: 'ai',
        shippingWeight: 3500,
        shippingLength: 40,
        shippingWidth: 30,
        shippingHeight: 25,
      );

      expect(client.lastPostPath, ApiEndpoints.postsInit);
      final fields = Map<String, String>.fromEntries(
        client.lastFormData!.fields,
      );
      expect(fields['categoryId'], 'cat-1');
      expect(fields['itemId'], 'item-1');
      expect(fields['brand'], 'Panasonic');
      expect(fields['mode'], 'ai');
      expect(fields['shippingWeight'], '3500');
      expect(fields['shippingLength'], '40');
      expect(fields['shippingWidth'], '30');
      expect(fields['shippingHeight'], '25');
      expect(fields.containsKey('itemCondition'), isFalse);
      expect(fields.containsKey('model'), isFalse);
    });

    test('getPickupAddressCoordinates parses valid lat/lng from pickup-address', () async {
      final client = _CapturingApiClient();
      final repo = PostRepository(client: client);
      final coords = await repo.getPickupAddressCoordinates();
      expect(coords, isNotNull);
      expect(coords!.latitude, closeTo(10.776889, 0.0001));
      expect(coords.longitude, closeTo(106.700806, 0.0001));
    });
  });

  group('Phase 2: CreateListingNotifier Step 1 shipping validation, pickup coords & finalize prompt', () {
    test('passes pickup-address coordinates to getShippingVehicles', () async {
      final repo = _Phase2FakePostRepository()
        ..pickupCoords = (latitude: 21.0285, longitude: 105.8542);
      final container = ProviderContainer(
        overrides: [postRepositoryProvider.overrideWithValue(repo)],
      );
      addTearDown(container.dispose);

      container.read(createListingNotifierProvider);
      await Future<void>.delayed(const Duration(milliseconds: 30));

      expect(repo.lastVehiclesLat, closeTo(21.0285, 0.0001));
      expect(repo.lastVehiclesLng, closeTo(105.8542, 0.0001));
    });

    test('validates weight >= 1 and length >= width in Step 1 before initPost, then forwards package and includes it in finalizeChat', () async {
      final repo = _Phase2FakePostRepository();
      final container = ProviderContainer(
        overrides: [
          postRepositoryProvider.overrideWithValue(repo),
          creditNotifierProvider.overrideWith(_NoopCreditNotifier.new),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(createListingNotifierProvider.notifier);
      await Future<void>.delayed(const Duration(milliseconds: 30));

      notifier.updateBasicSpecs(
        categoryId: 'cat-1',
        itemId: 'item-1',
        brand: 'Panasonic',
      );
      notifier.setPhotos([File('1.jpg'), File('2.jpg'), File('3.jpg')]);
      notifier.setPurchaseTimeNote('2024-06-15');

      // Invalid weight (< 1)
      notifier.setShippingPackage(
        const ShippingPackageModel(
          weightGrams: 0,
          lengthCm: 30,
          widthCm: 20,
          heightCm: 20,
        ),
      );
      expect(await notifier.initPost(mode: 'ai'), isFalse);
      expect(
        container.read(createListingNotifierProvider).errorMessage,
        contains('trọng lượng'),
      );

      // Invalid length < width
      notifier.setShippingPackage(
        const ShippingPackageModel(
          weightGrams: 3000,
          lengthCm: 20,
          widthCm: 35,
          heightCm: 20,
        ),
      );
      expect(await notifier.initPost(mode: 'ai'), isFalse);
      expect(
        container.read(createListingNotifierProvider).errorMessage,
        contains('Dài ≥ Rộng'),
      );

      // Valid shipping package passes Step 1 and sends shipping fields to initPost
      notifier.setShippingPackage(
        const ShippingPackageModel(
          weightGrams: 3500,
          lengthCm: 40,
          widthCm: 30,
          heightCm: 25,
        ),
      );
      notifier.setCanDisassemble(true);
      expect(await notifier.initPost(mode: 'ai'), isTrue);
      expect(repo.lastInitArgs?['shippingWeight'], 3500);
      expect(repo.lastInitArgs?['shippingLength'], 40);
      expect(repo.lastInitArgs?['shippingWidth'], 30);
      expect(repo.lastInitArgs?['shippingHeight'], 25);

      // Finalize AI chat includes weight, dimensions & canDisassemble in prompt
      expect(await notifier.finalizeDescription(), isTrue);
      expect(repo.lastFinalizeMessage, contains('3.5 kg (3500 g)'));
      expect(repo.lastFinalizeMessage, contains('40 × 30 × 25 cm'));
      expect(
        repo.lastFinalizeMessage,
        contains('có thể tháo rời linh kiện khi đóng gói'),
      );
    });
  });

  group('Phase 2: Step 1 & Step 2 UI alignment at 360x800 (zero overflow)', () {
    testWidgets('Step 1 shows Shipping Package inputs and hides Condition selector', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(360, 800);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repo = _Phase2FakePostRepository();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            postRepositoryProvider.overrideWithValue(repo),
            categoriesProvider.overrideWith(
              (ref) async => const [CategoryModel(id: 'cat-1', name: 'Nhà bếp')],
            ),
            itemsByCategoryProvider.overrideWith(
              (ref, catId) async => const [
                ItemModel(id: 'item-1', categoryId: 'cat-1', name: 'Nồi chiên'),
              ],
            ),
          ],
          child: const MaterialApp(home: Scaffold(body: Step1PhotosInit())),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));

      expect(
        find.text('Thông Số Đóng Gói Kiện Hàng (Bắt buộc) *'),
        findsOneWidget,
      );
      expect(find.text('Tình Trạng Thiết Bị Thực Tế *'), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Step 2 shows all 4 Condition options and read-only Shipping summary + sync button', (
      tester,
    ) async {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(360, 800);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final repo = _Phase2FakePostRepository();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [postRepositoryProvider.overrideWithValue(repo)],
          child: const MaterialApp(home: Scaffold(body: Step2AiChat())),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));

      expect(find.text('Tình trạng sản phẩm *'), findsOneWidget);
      expect(find.text('Mới 100% (chưa sử dụng)'), findsOneWidget);
      expect(find.text('Thông tin kiện hàng (từ Bước 1)'), findsOneWidget);
      expect(find.text('Đồng bộ vào mô tả'), findsOneWidget);
      expect(find.text('Chọn Nhanh Gói Chuẩn:'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  });
}
