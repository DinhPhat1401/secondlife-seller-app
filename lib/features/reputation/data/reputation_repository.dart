import 'package:secondlife_app_seller/core/network/api_client.dart';
import 'package:secondlife_app_seller/core/network/api_endpoints.dart';
import 'package:secondlife_app_seller/core/network/error_handler.dart';
import '../domain/reputation_models.dart';

class ReputationRepository {
  final ApiClient client;

  ReputationRepository({required this.client});

  /// Lấy thông tin điểm uy tín hiện tại của chính người bán đang đăng nhập
  Future<SellerReputationModel> getMyReputation() async {
    try {
      final response = await client.get<Map<String, dynamic>>(ApiEndpoints.sellerReputationMe);
      final data = response.data;
      if (data == null) {
        throw AppException(message: 'Không nhận được dữ liệu uy tín từ máy chủ');
      }
      final payload = data['data'] ?? data;
      return SellerReputationModel.fromJson(payload as Map<String, dynamic>);
    } catch (e) {
      if (e is AppException) rethrow;
      throw AppException(message: 'Lỗi tải điểm uy tín: $e');
    }
  }

  /// Lấy lịch sử biến động điểm uy tín và các sự cố vi phạm
  Future<List<ReputationHistoryItemModel>> getMyReputationHistory({
    int page = 0,
    int size = 20,
  }) async {
    try {
      final response = await client.get<Map<String, dynamic>>(
        '${ApiEndpoints.sellerReputationHistory}?page=$page&size=$size',
      );
      final data = response.data;
      if (data == null) return [];
      final payload = data['data'] ?? data;

      List items = [];
      if (payload is Map && payload.containsKey('content') && payload['content'] is List) {
        items = payload['content'] as List;
      } else if (payload is Map && payload.containsKey('items') && payload['items'] is List) {
        items = payload['items'] as List;
      } else if (payload is List) {
        items = payload;
      }

      return items.map((e) => ReputationHistoryItemModel.fromJson(e as Map<String, dynamic>)).toList();
    } catch (e) {
      if (e is AppException) rethrow;
      throw AppException(message: 'Lỗi tải lịch sử uy tín: $e');
    }
  }

  /// GET /api/v1/sellers/{sellerId}/reviews/summary
  Future<SellerReviewSummaryModel> getSellerReviewsSummary(
    String sellerId,
  ) async {
    try {
      final response = await client.get<Map<String, dynamic>>(
        ApiEndpoints.sellerReviewsSummary(sellerId),
      );
      final data = response.data;
      if (data == null) return SellerReviewSummaryModel(sellerId: sellerId);
      final payload = data['data'] ?? data;
      return SellerReviewSummaryModel.fromJson(payload as Map<String, dynamic>);
    } catch (_) {
      return SellerReviewSummaryModel(sellerId: sellerId);
    }
  }

  /// GET /api/v1/sellers/{sellerId}/reviews
  Future<List<SellerOrderReviewItemModel>> getSellerReviews(
    String sellerId, {
    int page = 0,
    int size = 20,
  }) async {
    final result = await getSellerReviewsPage(sellerId, page: page, size: size);
    return result.items;
  }

  /// GET /api/v1/sellers/{sellerId}/reviews with pagination metadata
  Future<({List<SellerOrderReviewItemModel> items, bool hasMore})>
  getSellerReviewsPage(
    String sellerId, {
    int page = 0,
    int size = 10,
  }) async {
    try {
      final response = await client.get<Map<String, dynamic>>(
        ApiEndpoints.sellerReviews(sellerId),
        queryParameters: {'page': page, 'size': size},
      );
      final data = response.data;
      if (data == null) return (items: const <SellerOrderReviewItemModel>[], hasMore: false);
      final payload = data['data'] ?? data;
      List items = const [];
      bool hasMore = false;
      if (payload is Map) {
        if (payload['content'] is List) {
          items = payload['content'] as List;
        } else if (payload['items'] is List) {
          items = payload['items'] as List;
        }
        if (payload['last'] is bool) {
          hasMore = payload['last'] == false;
        } else if (payload['totalPages'] is num) {
          hasMore = (page + 1) < (payload['totalPages'] as num).toInt();
        } else {
          hasMore = items.length >= size;
        }
      } else if (payload is List) {
        items = payload;
        hasMore = items.length >= size;
      }
      final parsed = items
          .whereType<Map<String, dynamic>>()
          .map(SellerOrderReviewItemModel.fromJson)
          .toList(growable: false);
      return (items: parsed, hasMore: hasMore);
    } catch (_) {
      return (items: const <SellerOrderReviewItemModel>[], hasMore: false);
    }
  }
}
