import 'package:dio/dio.dart';
import 'package:secondlife_app_seller/core/network/api_client.dart';
import 'package:secondlife_app_seller/core/network/api_endpoints.dart';
import 'package:secondlife_app_seller/core/network/api_response.dart';
import 'package:secondlife_app_seller/core/network/error_handler.dart';
import '../domain/order_models.dart';

class OrderRepository {
  final ApiClient client;

  OrderRepository({required this.client});

  Future<PageResponse<SellerOrderModel>> getSellerOrders({
    OrderStatus? status,
    String query = '',
    int page = 0,
    int size = 20,
  }) async {
    try {
      final feedRes = await client.get<Map<String, dynamic>>(
        ApiEndpoints.ordersFeed,
        queryParameters: {
          'perspective': 'seller',
          'filter': 'all',
          'q': query.trim(),
          'page': page,
          'size': size,
        },
      );
      final raw = feedRes.data;
      final data = raw?['data'] ?? raw;
      if (data is Map<String, dynamic> && data['items'] is List) {
        final rawItems = data['items'] as List;
        var items = rawItems
            .whereType<Map<String, dynamic>>()
            .where((e) => e['order'] is Map<String, dynamic>)
            .map(SellerOrderModel.fromFeedItem)
            .toList();
        if (status == OrderStatus.cancelled) {
          items = items
              .where(
                (o) =>
                    o.status == OrderStatus.cancelled ||
                    o.status == OrderStatus.expired,
              )
              .toList();
        } else if (status != null && status != OrderStatus.unknown) {
          items = items.where((o) => o.status == status).toList();
        }
        return PageResponse<SellerOrderModel>(
          items: items,
          page: page,
          size: size,
          totalElements: (data['totalElements'] as num?)?.toInt() ?? items.length,
          totalPages: (data['totalPages'] as num?)?.toInt() ?? 1,
          isLast: data['last'] == true || items.length < size,
        );
      }
    } catch (_) {
      // Fallback to legacy /api/v1/orders/seller below
    }

    final queryParams = <String, dynamic>{
      'page': page,
      'size': size,
    };
    if (status != null &&
        status != OrderStatus.unknown &&
        status != OrderStatus.cancelled) {
      queryParams['status'] = status.code;
    }

    final response = await client.get<Map<String, dynamic>>(
      ApiEndpoints.ordersSeller,
      queryParameters: queryParams,
    );

    final parsed = PageResponse.fromJson(
      response.data ?? {},
      (json) => SellerOrderModel.fromJson(json),
    );
    if (status == OrderStatus.cancelled) {
      final combined = parsed.items
          .where(
            (o) =>
                o.status == OrderStatus.cancelled ||
                o.status == OrderStatus.expired,
          )
          .toList();
      return PageResponse<SellerOrderModel>(
        items: combined,
        page: parsed.page,
        size: parsed.size,
        totalElements: combined.length,
        totalPages: parsed.totalPages,
        isLast: parsed.isLast,
      );
    }
    return parsed;
  }

  /// PUT /api/v1/orders/{orderId}/confirm
  Future<void> confirmOrder(String orderId) async {
    await client.put<Map<String, dynamic>>(ApiEndpoints.orderConfirm(orderId));
  }

  /// PUT /api/v1/orders/{orderId}/ready-for-pickup
  Future<void> readyForPickup(String orderId) async {
    await client.put<Map<String, dynamic>>(
      ApiEndpoints.orderReadyForPickup(orderId),
    );
  }

  Future<SellerOrderModel> markAsShipped(String orderId) async {
    final response = await client.put<Map<String, dynamic>>(
      '/api/v1/orders/$orderId/shipped',
    );
    final payload = response.data?['data'] ?? response.data!;
    return SellerOrderModel.fromJson(payload as Map<String, dynamic>);
  }

  Future<SellerOrderModel> cancelOrder(
    String orderId, [
    String reasonCode = 'SELLER_CANNOT_FULFILL',
  ]) async {
    final normalized = reasonCode == 'SELLER_OUT_OF_STOCK'
        ? 'SELLER_OUT_OF_STOCK'
        : 'SELLER_CANNOT_FULFILL';
    final response = await client.put<Map<String, dynamic>>(
      '/api/v1/orders/$orderId/cancel',
      data: {'reasonCode': normalized, 'reason': normalized},
    );
    final payload = response.data?['data'] ?? response.data!;
    return SellerOrderModel.fromJson(payload as Map<String, dynamic>);
  }

  Future<Map<String, dynamic>> getCommission(String orderId) async {
    final response = await client.get<Map<String, dynamic>>(
      ApiEndpoints.orderCommission(orderId),
    );
    return response.data ?? {};
  }

  Future<Map<String, dynamic>> getSettlement(String orderId) async {
    final response = await client.get<Map<String, dynamic>>(
      ApiEndpoints.orderSettlement(orderId),
    );
    return response.data ?? {};
  }

  Future<PageResponse<SellerInspectionOrderModel>> getSellerInspectionOrders({
    int page = 0,
    int size = 20,
  }) async {
    final response = await client.get<Map<String, dynamic>>(
      ApiEndpoints.inspectionMySellerOrders,
      queryParameters: {'page': page, 'size': size},
    );
    final payload = response.data?['data'] ?? response.data ?? {};
    return PageResponse.fromJson(
      payload as Map<String, dynamic>,
      (json) => SellerInspectionOrderModel.fromJson(json),
    );
  }

  Future<SellerInspectionOrderModel> getInspectionOrderDetail(
    String orderId,
  ) async {
    final response = await client.get<Map<String, dynamic>>(
      ApiEndpoints.inspectionOrder(orderId),
    );
    final payload = response.data?['data'] ?? response.data!;
    return SellerInspectionOrderModel.fromJson(payload as Map<String, dynamic>);
  }

  Future<SellerInspectionOrderModel> respondInspectionRequest(
    String orderId, {
    required String action,
    bool? sellerConsentZin,
    String? rejectionReason,
    String? counterFeePayer,
    int? counterBuyerFeePercent,
    String? counterOrderType,
  }) async {
    final body = <String, dynamic>{
      'action': action,
      'sellerConsentZin': ?sellerConsentZin,
      if (rejectionReason != null && rejectionReason.isNotEmpty)
        'rejectionReason': rejectionReason,
      'counterFeePayer': ?counterFeePayer,
      'counterBuyerFeePercent': ?counterBuyerFeePercent,
      'counterOrderType': ?counterOrderType,
    };
    final response = await client.post<Map<String, dynamic>>(
      ApiEndpoints.inspectionRespond(orderId),
      data: body,
    );
    final payload = response.data?['data'] ?? response.data!;
    return SellerInspectionOrderModel.fromJson(payload as Map<String, dynamic>);
  }

  Future<SellerInspectionOrderModel> payInspectionFee(
    String orderId, {
    String? preListingQuoteId,
  }) async {
    final response = await client.post<Map<String, dynamic>>(
      ApiEndpoints.inspectionPayFee(orderId),
      queryParameters: {
        if (preListingQuoteId != null && preListingQuoteId.isNotEmpty)
          'preListingQuoteId': preListingQuoteId,
      },
    );
    final payload = response.data?['data'] ?? response.data!;
    return SellerInspectionOrderModel.fromJson(payload as Map<String, dynamic>);
  }

  /// POST /api/v1/inspector/orders/{orderId}/schedule (SELLER role)
  Future<SellerInspectionOrderModel> scheduleAppointment(
    String orderId, {
    required DateTime scheduledAt,
    required String shift, // MORNING | AFTERNOON
    String? note,
  }) async {
    final response = await client.post<Map<String, dynamic>>(
      ApiEndpoints.inspectionSchedule(orderId),
      data: {
        'scheduledAt': scheduledAt.toUtc().toIso8601String(),
        'shift': shift,
        if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
      },
    );
    final payload = response.data?['data'] ?? response.data!;
    return SellerInspectionOrderModel.fromJson(payload as Map<String, dynamic>);
  }

  /// POST /api/v1/inspector/orders/{orderId}/appointment/accept-counter (SELLER role)
  Future<SellerInspectionOrderModel> acceptAppointmentCounter(
    String orderId,
  ) async {
    final response = await client.post<Map<String, dynamic>>(
      ApiEndpoints.inspectionAcceptCounterAppointment(orderId),
    );
    final payload = response.data?['data'] ?? response.data!;
    return SellerInspectionOrderModel.fromJson(payload as Map<String, dynamic>);
  }

  Future<Map<String, dynamic>> getOrCreateHomeCheckInCode(
    String orderId,
  ) async {
    final response = await client.post<Map<String, dynamic>>(
      ApiEndpoints.inspectionCheckInCode(orderId),
    );
    final payload = response.data?['data'] ?? response.data ?? {};
    return payload as Map<String, dynamic>;
  }

  Future<SellerInspectionOrderModel> submitInspectionAppeal(
    String orderId, {
    required String reason,
    List<String>? evidenceUrls,
    List<String>? contestedItemIds,
    String? note,
  }) async {
    final body = <String, dynamic>{
      'reason': reason,
      if (evidenceUrls != null && evidenceUrls.isNotEmpty)
        'evidenceUrls': evidenceUrls,
      if (contestedItemIds != null && contestedItemIds.isNotEmpty)
        'contestedItemIds': contestedItemIds,
      if (note != null && note.isNotEmpty) 'note': note,
    };
    final response = await client.post<Map<String, dynamic>>(
      ApiEndpoints.inspectionAppeal(orderId),
      data: body,
    );
    final payload = response.data?['data'] ?? response.data!;
    return SellerInspectionOrderModel.fromJson(payload as Map<String, dynamic>);
  }

  Future<SellerInspectionOrderModel> acceptFailedInspection(
    String orderId,
  ) async {
    final response = await client.post<Map<String, dynamic>>(
      ApiEndpoints.inspectionAcceptFailed(orderId),
    );
    final payload = response.data?['data'] ?? response.data!;
    return SellerInspectionOrderModel.fromJson(payload as Map<String, dynamic>);
  }

  /// GET /api/v1/inspection/orders/{orderId}/return-fee
  Future<InspectionReturnFeeModel?> getInspectionReturnFee(
    String orderId,
  ) async {
    try {
      final response = await client.get<dynamic>(
        ApiEndpoints.inspectionReturnFee(orderId),
      );
      return InspectionReturnFeeModel.tryFromJson(response.data);
    } catch (_) {
      return null;
    }
  }

  /// POST /api/v1/inspection/orders/{orderId}/return-fee/pay
  Future<InspectionReturnFeeModel> payInspectionReturnFee(
    String orderId, {
    required double maxAmount,
  }) async {
    try {
      final response = await client.post<dynamic>(
        ApiEndpoints.inspectionPayReturnFee(orderId),
        data: {'maxAmount': maxAmount},
      );
      final parsed = InspectionReturnFeeModel.tryFromJson(response.data);
      if (parsed == null) {
        throw AppException(
          message: 'Dữ liệu đối soát cước hoàn không hợp lệ.',
        );
      }
      return parsed;
    } on DioException catch (e) {
      throw AppException.fromDio(e);
    } on AppException {
      rethrow;
    } catch (_) {
      throw AppException(
        message:
            'Không thể nộp cước hoàn từ ví lúc này. Vui lòng kiểm tra lại số dư ví.',
      );
    }
  }
}
