import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';
import 'package:secondlife_app_seller/core/config/app_config.dart';
import 'package:secondlife_app_seller/core/network/api_client.dart';
import 'package:secondlife_app_seller/core/network/api_endpoints.dart';
import 'package:secondlife_app_seller/core/network/error_handler.dart';
import '../domain/post_models.dart';

class PostRepository {
  final ApiClient client;

  PostRepository({required this.client});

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
    final formData = FormData();
    final tempFilesToDelete = <File>[];
    Directory? tempDir;
    try {
      tempDir = await getTemporaryDirectory();
    } catch (_) {}

    try {
      for (int i = 0; i < photos.length; i++) {
        final photo = photos[i];
        File uploadFile = photo;

        // Avoid triple-compression: only compress here if file is large (> 2MB)
        // or not already in an accepted static web format (jpg/jpeg/png/webp).
        final lowerPath = photo.path.toLowerCase();
        final isAcceptedFormat =
            lowerPath.endsWith('.jpg') ||
            lowerPath.endsWith('.jpeg') ||
            lowerPath.endsWith('.png') ||
            lowerPath.endsWith('.webp');
        int fileBytes = 0;
        try {
          fileBytes = await photo.length();
        } catch (_) {}

        if (!isAcceptedFormat || fileBytes > 2 * 1024 * 1024) {
          try {
            final cachePath = tempDir != null
                ? '${tempDir.path}/upload_opt_${DateTime.now().millisecondsSinceEpoch}_$i.jpg'
                : '${photo.parent.path}/upload_opt_${DateTime.now().millisecondsSinceEpoch}_$i.jpg';
            final compressed = await FlutterImageCompress.compressAndGetFile(
              photo.absolute.path,
              cachePath,
              format: CompressFormat.jpeg,
              quality: 86,
              minWidth: 1200,
              minHeight: 1200,
              keepExif: false,
            );
            if (compressed != null && await File(compressed.path).exists()) {
              uploadFile = File(compressed.path);
              tempFilesToDelete.add(uploadFile);
            }
          } catch (_) {}
        }

        final uploadPathLower = uploadFile.path.toLowerCase();
        String ext = 'jpg';
        String subtype = 'jpeg';
        if (uploadPathLower.endsWith('.png')) {
          ext = 'png';
          subtype = 'png';
        } else if (uploadPathLower.endsWith('.webp')) {
          ext = 'webp';
          subtype = 'webp';
        }

        final fileName =
            'listing_img_${DateTime.now().millisecondsSinceEpoch}_$i.$ext';

        formData.files.add(
          MapEntry(
            'images',
            await MultipartFile.fromFile(
              uploadFile.path,
              filename: fileName,
              contentType: DioMediaType('image', subtype),
            ),
          ),
        );
      }

      if (categoryId != null && categoryId.isNotEmpty) {
        formData.fields.add(MapEntry('categoryId', categoryId));
      }
      if (itemId != null && itemId.isNotEmpty) {
        formData.fields.add(MapEntry('itemId', itemId));
      }
      if (brand != null && brand.isNotEmpty) {
        formData.fields.add(MapEntry('brand', brand));
      }
      if (mode != null && mode.isNotEmpty) {
        formData.fields.add(MapEntry('mode', mode));
      }
      if (shippingWeight != null && shippingWeight > 0) {
        formData.fields.add(
          MapEntry('shippingWeight', shippingWeight.toString()),
        );
      }
      if (shippingLength != null && shippingLength > 0) {
        formData.fields.add(
          MapEntry('shippingLength', shippingLength.toString()),
        );
      }
      if (shippingWidth != null && shippingWidth > 0) {
        formData.fields.add(
          MapEntry('shippingWidth', shippingWidth.toString()),
        );
      }
      if (shippingHeight != null && shippingHeight > 0) {
        formData.fields.add(
          MapEntry('shippingHeight', shippingHeight.toString()),
        );
      }

      final response = await client.post<Map<String, dynamic>>(
        ApiEndpoints.postsInit,
        data: formData,
        options: Options(
          contentType: 'multipart/form-data',
          sendTimeout: const Duration(seconds: 90),
          receiveTimeout: AppConfig.aiTimeout,
        ),
      );

      if (response.data == null) {
        throw AppException(
          message: 'Không nhận được dữ liệu khởi tạo tin đăng từ máy chủ',
        );
      }
      final payload = response.data!['data'] ?? response.data!;
      return PostInitResponseModel.fromJson(payload as Map<String, dynamic>);
    } finally {
      for (final file in tempFilesToDelete) {
        try {
          if (await file.exists()) {
            await file.delete();
          }
        } catch (_) {}
      }
    }
  }

  Future<({String? sessionId, String reply})> sendAiChat({
    String? sessionId,
    String? postId,
    required String message,
  }) async {
    final fields = <String, dynamic>{
      'message': message,
      'sessionId': ?sessionId,
      'postId': ?postId,
    };
    final formData = FormData.fromMap(fields);

    final response = await client.post<dynamic>(
      ApiEndpoints.aiChat,
      data: formData,
      options: Options(
        contentType: 'multipart/form-data',
        sendTimeout: const Duration(seconds: 45),
        receiveTimeout: AppConfig.aiTimeout,
      ),
    );

    final data = response.data;
    if (data is Map) {
      final payload = data['data'] ?? data;
      final reply =
          payload['reply'] ?? payload['message'] ?? payload['response'] ?? '';
      final returnedSessionId = payload['sessionId']?.toString();
      return (
        sessionId: returnedSessionId ?? sessionId,
        reply: reply.toString(),
      );
    } else if (data is String) {
      return (sessionId: sessionId, reply: data);
    }
    throw AppException(message: 'Không nhận được phản hồi từ AI');
  }

  Future<PostFinalizeResponseModel> finalizeChat({
    required String sessionId,
    String? message,
  }) async {
    try {
      final response = await client.post<Map<String, dynamic>>(
        ApiEndpoints.postFinalizeChat(sessionId),
        data: message != null ? {'message': message} : {},
        options: Options(
          sendTimeout: const Duration(seconds: 30),
          receiveTimeout: AppConfig.aiTimeout,
        ),
      );

      final data = response.data;
      if (data != null) {
        final model = PostFinalizeResponseModel.fromJson(data);
        if (model.description.isNotEmpty) {
          return model;
        }
      }
    } on DioException catch (dioErr) {
      final status = dioErr.response?.statusCode;
      final bodyStr = dioErr.response?.data?.toString() ?? '';
      if (status == 409 ||
          bodyStr.toLowerCase().contains('already completed')) {
        try {
          final regenText = await regenerateChat(
            sessionId: sessionId,
            message: message,
          );
          return PostFinalizeResponseModel(description: regenText);
        } catch (_) {}
      }
      rethrow;
    }
    throw AppException(message: 'Không thể tổng hợp bài mô tả từ trợ lý AI');
  }

  Future<String> regenerateChat({
    required String sessionId,
    String? message,
  }) async {
    final response = await client.post<Map<String, dynamic>>(
      ApiEndpoints.postRegenerateChat(sessionId),
      data: message != null ? {'message': message} : {},
      options: Options(
        sendTimeout: const Duration(seconds: 30),
        receiveTimeout: AppConfig.aiTimeout,
      ),
    );

    final data = response.data ?? {};
    final desc =
        data['description'] ??
        data['finalDescription'] ??
        data['data']?['description'];
    if (desc != null && desc.toString().isNotEmpty) {
      return desc.toString();
    }
    throw AppException(message: 'Không thể tạo lại mô tả từ máy chủ');
  }

  Future<String> suggestTitle({required String postId, String? context}) async {
    final response = await client.post<Map<String, dynamic>>(
      ApiEndpoints.postSuggestTitle(postId),
      data: context != null ? {'context': context} : {},
      options: Options(
        sendTimeout: const Duration(seconds: 30),
        receiveTimeout: const Duration(seconds: 60),
      ),
    );

    final data = response.data ?? {};
    final title = data['title'] ?? data['data']?['title'];
    if (title != null && (title as String).isNotEmpty) {
      return title;
    }
    throw AppException(message: 'Không thể gợi ý tiêu đề từ máy chủ');
  }

  Future<Map<String, dynamic>> acceptDescription({
    required String postId,
    String? description,
  }) async {
    final response = await client.post<Map<String, dynamic>>(
      ApiEndpoints.postAcceptDescription(postId),
      data: description != null && description.isNotEmpty
          ? {'description': description}
          : {},
      options: Options(
        sendTimeout: const Duration(seconds: 30),
        receiveTimeout: const Duration(seconds: 30),
      ),
    );
    if (response.data == null) {
      throw AppException(message: 'Xác nhận mô tả sản phẩm thất bại');
    }
    return (response.data!['data'] ?? response.data!) as Map<String, dynamic>;
  }

  Future<AiPriceEstimationModel> estimatePrice({required String postId}) async {
    final response = await client.post<Map<String, dynamic>>(
      ApiEndpoints.postAiPriceEstimation(postId),
      data: {'requestId': const Uuid().v4()},
      options: Options(
        sendTimeout: const Duration(seconds: 30),
        receiveTimeout: const Duration(seconds: 60),
      ),
    );

    if (response.data == null) {
      throw AppException(
        message: 'Không nhận được kết quả định giá từ máy chủ',
      );
    }
    final payload = response.data!['data'] ?? response.data!;
    return AiPriceEstimationModel.fromJson(payload as Map<String, dynamic>);
  }

  /// GET /api/v1/posts/{id}/ai-price-estimation/history
  Future<List<AiPriceEstimationModel>> getAiPriceEstimationHistory(
    String postId,
  ) async {
    try {
      final response = await client.get<Map<String, dynamic>>(
        ApiEndpoints.postAiPriceEstimationHistory(postId),
      );
      if (response.data == null) return [];
      final payload = response.data!['data'] ?? response.data!;
      List list = [];
      if (payload is List) {
        list = payload;
      } else if (payload is Map && payload['content'] is List) {
        list = payload['content'] as List;
      }
      return list
          .map(
            (e) => AiPriceEstimationModel.fromJson(e as Map<String, dynamic>),
          )
          .toList();
    } catch (e) {
      return [];
    }
  }

  /// PATCH /api/v1/posts/my-posts/{id}/item (reclassify item)
  Future<void> reclassifyPostItem({
    required String postId,
    required String itemId,
  }) async {
    await client.patch<Map<String, dynamic>>(
      ApiEndpoints.myPostItem(postId),
      data: {'itemId': itemId},
    );
  }

  /// PUT /api/v1/posts/{id}/shipping-package
  /// Matches Backend `ShippingParcel(weight, length, width, height)`.
  Future<void> updateShippingPackage({
    required String postId,
    required int weightGrams,
    required int lengthCm,
    required int widthCm,
    required int heightCm,
  }) async {
    await client.put<Map<String, dynamic>>(
      ApiEndpoints.postShippingPackage(postId),
      data: {
        'weight': weightGrams,
        'length': lengthCm,
        'width': widthCm,
        'height': heightCm,
      },
    );
  }

  /// GET /api/v1/shipping/pickup-address
  /// Extracts seller pickup latitude & longitude if configured, or null gracefully.
  Future<({double latitude, double longitude})?>
      getPickupAddressCoordinates() async {
    try {
      final response = await client.get<Map<String, dynamic>>(
        ApiEndpoints.shippingPickupAddress,
      );
      final data = response.data;
      if (data == null) return null;
      final payload = data['data'] ?? data;
      if (payload is! Map<String, dynamic>) return null;
      final rawLat = payload['latitude'];
      final rawLng = payload['longitude'];
      final lat = rawLat is num
          ? rawLat.toDouble()
          : double.tryParse(rawLat?.toString() ?? '');
      final lng = rawLng is num
          ? rawLng.toDouble()
          : double.tryParse(rawLng?.toString() ?? '');
      if (lat != null &&
          lng != null &&
          lat.isFinite &&
          lng.isFinite &&
          lat >= -90 &&
          lat <= 90 &&
          lng >= -180 &&
          lng <= 180) {
        return (latitude: lat, longitude: lng);
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  /// GET /api/v1/shipping/vehicles?latitude=&longitude=
  Future<ShippingVehicleCatalogModel> getShippingVehicles({
    double? latitude,
    double? longitude,
  }) async {
    final queryParams = <String, dynamic>{};
    if (latitude != null && longitude != null) {
      queryParams['latitude'] = latitude;
      queryParams['longitude'] = longitude;
    }
    final response = await client.get<Map<String, dynamic>>(
      ApiEndpoints.shippingVehicles,
      queryParameters: queryParams.isNotEmpty ? queryParams : null,
    );
    if (response.data == null) {
      throw AppException(
        message: 'Không tải được danh mục phương tiện Lalamove.',
      );
    }
    return ShippingVehicleCatalogModel.fromJson(response.data!);
  }

  /// GET /api/v1/posts/{postId}/draft
  Future<Map<String, dynamic>> getDraft(String postId) async {
    final response = await client.get<Map<String, dynamic>>(
      ApiEndpoints.postDraft(postId),
    );
    final data = response.data;
    if (data == null) {
      throw AppException(message: 'Không tải được thông tin bản nháp.');
    }
    return (data['data'] is Map<String, dynamic>
        ? data['data'] as Map<String, dynamic>
        : data);
  }

  /// GET /api/v1/inspection/high-value-policy
  Future<HighValuePolicyModel> getHighValuePolicy() async {
    final response = await client.get<Map<String, dynamic>>(
      ApiEndpoints.inspectionHighValuePolicy,
    );
    if (response.data == null) {
      throw const FormatException(
        'Máy chủ chưa trả về chính sách ngưỡng kiểm định.',
      );
    }
    return HighValuePolicyModel.fromJson(response.data!);
  }

  /// GET /api/v1/inspection/centers
  Future<List<Map<String, dynamic>>> getInspectionCenters() async {
    try {
      final response = await client.get<dynamic>(
        ApiEndpoints.inspectionCenters,
      );
      final raw = response.data;
      final list = raw is List
          ? raw
          : (raw is Map ? (raw['data'] ?? raw['items'] ?? const []) : const []);
      if (list is List) {
        return list.whereType<Map<String, dynamic>>().toList();
      }
      return const [];
    } catch (_) {
      return const [];
    }
  }

  /// POST /api/v1/inspection/posts/{postId}/pre-listing/quote
  Future<PreListingQuoteModel> getPreListingQuote({
    required String postId,
    required String orderType, // AT_HOME | AT_CENTER
  }) async {
    final response = await client.post<Map<String, dynamic>>(
      ApiEndpoints.preListingQuote(postId),
      data: {'orderType': orderType},
    );
    if (response.data == null) {
      throw AppException(message: 'Không nhận được báo giá kiểm định trước.');
    }
    return PreListingQuoteModel.fromJson(response.data!);
  }

  /// POST /api/v1/inspection/posts/{postId}/pre-listing/confirm
  Future<Map<String, dynamic>> confirmPreListingInspection({
    required String postId,
    required String quoteId,
    bool sellerConsentZin = true,
  }) async {
    final response = await client.post<Map<String, dynamic>>(
      ApiEndpoints.preListingConfirm(postId),
      data: {'quoteId': quoteId, 'sellerConsentZin': sellerConsentZin},
    );
    final data = response.data;
    if (data == null) {
      throw AppException(message: 'Xác nhận kiểm định trước thất bại.');
    }
    return (data['data'] is Map<String, dynamic>
        ? data['data'] as Map<String, dynamic>
        : data);
  }

  Future<void> updateDraft({
    required String postId,
    required Map<String, dynamic> data,
  }) async {
    await client.put<Map<String, dynamic>>(
      ApiEndpoints.postDraft(postId),
      data: data,
    );
  }

  Future<Map<String, dynamic>> getMyPostDetail(String postId) async {
    final response = await client.get<Map<String, dynamic>>(
      ApiEndpoints.myPostDetail(postId),
    );
    final data = response.data;
    if (data == null) {
      throw AppException(message: 'Không tải được thông tin tin đăng.');
    }
    return data;
  }

  Future<String> getDraftQuestionTemplate(String postId) async {
    final response = await client.post<Map<String, dynamic>>(
      ApiEndpoints.draftQuestionTemplate(postId),
    );
    final data = response.data;
    if (data == null) {
      throw AppException(message: 'Không tải được bộ câu hỏi sản phẩm.');
    }
    final payload = data['data'] ?? data;
    final templateText = (payload['templateText'] ?? '').toString().trim();
    if (templateText.isEmpty) {
      throw AppException(message: 'Bộ câu hỏi sản phẩm hiện đang trống.');
    }
    return templateText;
  }

  Future<PostSubmitResponseModel> submitPost({
    required String postId,
    required Map<String, dynamic> data,
  }) async {
    final response = await client.post<Map<String, dynamic>>(
      ApiEndpoints.postSubmit(postId),
      data: data,
    );

    if (response.data == null) {
      throw AppException(message: 'Gửi duyệt tin đăng thất bại');
    }
    final payload = response.data!['data'] ?? response.data!;
    return PostSubmitResponseModel.fromJson(payload as Map<String, dynamic>);
  }

  Future<void> publishInspectedPost(String postId) async {
    await client.post<Map<String, dynamic>>(
      ApiEndpoints.publishInspectedPost(postId),
    );
  }

  /// PATCH /api/v1/posts/my-posts/{postId}/availability
  Future<void> setListingPaused(
    String postId, {
    required bool paused,
  }) async {
    await client.patch<Map<String, dynamic>>(
      ApiEndpoints.postAvailability(postId),
      data: {'paused': paused},
    );
  }

  /// POST /api/v1/posts/{postId}/cancel-pending-inspection
  Future<void> cancelPendingInspection(String postId) async {
    await client.post<Map<String, dynamic>>(
      ApiEndpoints.cancelPendingInspection(postId),
    );
  }

  Future<List<SellerListingItemModel>> getMyPosts({
    String? status,
    int page = 0,
    int size = 20,
  }) async {
    final listings = <SellerListingItemModel>[];
    var currentPage = page;
    var isLastPage = false;

    while (!isLastPage) {
      final queryParams = <String, dynamic>{
        'page': currentPage,
        'size': size,
        'sort': 'createdAt,desc',
      };
      if (status != null && status.isNotEmpty && status != 'ALL') {
        queryParams['status'] = status;
      }

      final response = await client.get<Map<String, dynamic>>(
        ApiEndpoints.myPosts,
        queryParameters: queryParams,
      );

      final responseData = response.data;
      final pageData = responseData?['data'] is Map<String, dynamic>
          ? responseData!['data'] as Map<String, dynamic>
          : responseData;

      List<dynamic> pageItems = [];
      if (pageData != null) {
        if (pageData['items'] is List) {
          pageItems = pageData['items'] as List;
        } else if (pageData['content'] is List) {
          pageItems = pageData['content'] as List;
        } else if (pageData['data'] is List) {
          pageItems = pageData['data'] as List;
        }
      }

      listings.addAll(
        pageItems.map(
          (item) =>
              SellerListingItemModel.fromJson(item as Map<String, dynamic>),
        ),
      );

      final serverLastPage = pageData?['isLast'] ?? pageData?['last'];
      isLastPage = pageItems.isEmpty ||
          currentPage >= 49 ||
          (serverLastPage is bool ? serverLastPage : pageItems.length < size);
      currentPage++;
    }

    return listings;
  }

  Future<bool> deletePost(String postId) async {
    await client.delete<void>(ApiEndpoints.postDelete(postId));
    return true;
  }

  Future<bool> deleteDraft(String postId) async {
    await client.delete<void>(ApiEndpoints.postDraft(postId));
    return true;
  }

  Future<bool> boostListing(String postId) async {
    await client.post<Map<String, dynamic>>(ApiEndpoints.postBoost(postId));
    return true;
  }
}
