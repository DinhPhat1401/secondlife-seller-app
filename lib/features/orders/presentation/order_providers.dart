import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import 'package:secondlife_app_seller/core/network/error_handler.dart';
import 'package:secondlife_app_seller/features/auth/presentation/auth_providers.dart';
import 'package:secondlife_app_seller/features/shipments/data/shipment_repository.dart';
import 'package:secondlife_app_seller/features/shipments/domain/shipment_models.dart';
import 'package:secondlife_app_seller/features/wallet/presentation/wallet_providers.dart';
import '../data/order_repository.dart';
import '../domain/order_models.dart';

final orderRepositoryProvider = Provider<OrderRepository>((ref) {
  final client = ref.watch(apiClientProvider);
  return OrderRepository(client: client);
});

final sellerInspectionOrderProvider = FutureProvider.autoDispose
    .family<SellerInspectionOrderModel, String>((ref, orderId) async {
      final order = await ref
          .watch(orderRepositoryProvider)
          .getInspectionOrderDetail(orderId);
      if (ref.mounted && order.isAtCenter) {
        ref
            .read(orderListNotifierProvider.notifier)
            .loadInspectionShipments(orderId);
      }
      return order;
    });

final sellerInspectionReturnFeeProvider = FutureProvider.autoDispose
    .family<InspectionReturnFeeModel?, String>((ref, orderId) async {
      return ref.watch(orderRepositoryProvider).getInspectionReturnFee(orderId);
    });

class OrderListState {
  final bool isLoading;
  final String? errorMessage;
  final String? inspectionErrorMessage;
  final OrderStatus? selectedStatus;
  final String searchQuery;
  final List<SellerOrderModel> orders;
  final List<SellerInspectionOrderModel> inspectionOrders;
  final Map<String, List<ShipmentTrackingModel>> orderShipmentsByOrder;
  final Map<String, List<ShipmentTrackingModel>> inspectionShipmentsByOrder;
  final Map<String, SellerCommissionPreviewModel> commissionsByOrder;
  final Map<String, String> homeCheckInCodes;

  const OrderListState({
    this.isLoading = false,
    this.errorMessage,
    this.inspectionErrorMessage,
    this.selectedStatus,
    this.searchQuery = '',
    this.orders = const [],
    this.inspectionOrders = const [],
    this.orderShipmentsByOrder = const {},
    this.inspectionShipmentsByOrder = const {},
    this.commissionsByOrder = const {},
    this.homeCheckInCodes = const {},
  });

  OrderListState copyWith({
    bool? isLoading,
    String? errorMessage,
    String? inspectionErrorMessage,
    bool clearInspectionError = false,
    OrderStatus? selectedStatus,
    bool clearStatus = false,
    String? searchQuery,
    List<SellerOrderModel>? orders,
    List<SellerInspectionOrderModel>? inspectionOrders,
    Map<String, List<ShipmentTrackingModel>>? orderShipmentsByOrder,
    Map<String, List<ShipmentTrackingModel>>? inspectionShipmentsByOrder,
    Map<String, SellerCommissionPreviewModel>? commissionsByOrder,
    Map<String, String>? homeCheckInCodes,
  }) {
    return OrderListState(
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage,
      inspectionErrorMessage: clearInspectionError
          ? null
          : (inspectionErrorMessage ?? this.inspectionErrorMessage),
      selectedStatus: clearStatus
          ? null
          : (selectedStatus ?? this.selectedStatus),
      searchQuery: searchQuery ?? this.searchQuery,
      orders: orders ?? this.orders,
      inspectionOrders: inspectionOrders ?? this.inspectionOrders,
      orderShipmentsByOrder:
          orderShipmentsByOrder ?? this.orderShipmentsByOrder,
      inspectionShipmentsByOrder:
          inspectionShipmentsByOrder ?? this.inspectionShipmentsByOrder,
      commissionsByOrder: commissionsByOrder ?? this.commissionsByOrder,
      homeCheckInCodes: homeCheckInCodes ?? this.homeCheckInCodes,
    );
  }
}

class OrderListNotifier extends Notifier<OrderListState> {
  @override
  OrderListState build() {
    ref.onDispose(() => _readGeneration++);
    final userId = ref.watch(
      authNotifierProvider.select(
        (s) => s.isAuthenticated && s.user?.isSeller == true ? s.user?.id : null,
      ),
    );
    if (userId != null && userId.isNotEmpty) {
      Future.microtask(() => loadOrders());
      return const OrderListState(isLoading: true);
    }
    return const OrderListState();
  }

  OrderRepository get _repo => ref.read(orderRepositoryProvider);
  ShipmentRepository get _shipmentRepo => ref.read(shipmentRepositoryProvider);

  int _readGeneration = 0;

  Future<void> loadOrders({OrderStatus? status, String? query}) async {
    final generation = ++_readGeneration;
    final activeQuery = query ?? state.searchQuery;
    state = state.copyWith(
      isLoading: true,
      errorMessage: null,
      clearInspectionError: true,
      selectedStatus: status,
      clearStatus: status == null,
      searchQuery: activeQuery,
    );
    List<SellerOrderModel>? orders;
    List<SellerInspectionOrderModel>? inspectionOrders;
    String? orderError;
    String? inspectionError;
    // Each tab can load successfully even if the other endpoint fails.
    await Future.wait([
      () async {
        try {
          final page = await _repo.getSellerOrders(
            status: status,
            query: activeQuery,
            page: 0,
            size: 50,
          );
          orders = page.items;
        } catch (e) {
          orderError = e.toString();
        }
      }(),
      () async {
        try {
          final page = await _repo.getSellerInspectionOrders(page: 0, size: 50);
          inspectionOrders = page.items;
        } catch (e) {
          inspectionError = e.toString();
        }
      }(),
    ]);
    if (!ref.mounted) return;
    if (!ref.mounted || generation != _readGeneration) return;
    state = state.copyWith(
      isLoading: false,
      orders: orders,
      inspectionOrders: inspectionOrders,
      errorMessage: orderError,
      inspectionErrorMessage: inspectionError,
    );
    for (final ord in orders ?? <SellerOrderModel>[]) {
      if (ord.id.isNotEmpty &&
          (ord.sellerConfirmedAt != null ||
              ord.status == OrderStatus.confirmed ||
              ord.status == OrderStatus.shipping ||
              ord.status == OrderStatus.delivered ||
              ord.orderReturn != null)) {
        loadOrderShipments(ord.id);
      }
      if (ord.id.isNotEmpty &&
          ord.commissionPreview == null &&
          ord.platformFee <= 0 &&
          ord.itemPrice > 0 &&
          ord.status != OrderStatus.cancelled &&
          ord.status != OrderStatus.expired &&
          !state.commissionsByOrder.containsKey(ord.id)) {
        loadOrderCommission(ord.id);
      }
    }
    for (final insp in inspectionOrders ?? <SellerInspectionOrderModel>[]) {
      if (insp.isAtCenter) {
        loadInspectionShipments(insp.id);
      }
    }
  }

  void setSearchQuery(String query) {
    state = state.copyWith(searchQuery: query);
  }

  Future<SellerCommissionPreviewModel?> loadOrderCommission(
    String orderId,
  ) async {
    try {
      final raw = await _repo.getCommission(orderId);
      final data = raw['data'] ?? raw;
      if (data is Map && ref.mounted) {
        final preview = SellerCommissionPreviewModel.fromJson(
          Map<String, dynamic>.from(data),
        );
        final updated = Map<String, SellerCommissionPreviewModel>.from(
          state.commissionsByOrder,
        );
        updated[orderId] = preview;
        state = state.copyWith(commissionsByOrder: updated);
        return preview;
      }
    } catch (_) {}
    return state.commissionsByOrder[orderId];
  }

  Future<List<ShipmentTrackingModel>> loadOrderShipments(String orderId) async {
    try {
      final list = await _shipmentRepo.getOrderShipments(orderId);
      if (!ref.mounted) return list;
      final updated = Map<String, List<ShipmentTrackingModel>>.from(
        state.orderShipmentsByOrder,
      );
      updated[orderId] = list;
      state = state.copyWith(orderShipmentsByOrder: updated);
      return list;
    } catch (_) {
      return state.orderShipmentsByOrder[orderId] ?? const [];
    }
  }

  Future<List<ShipmentTrackingModel>> loadInspectionShipments(
    String inspectionOrderId,
  ) async {
    try {
      final list = await _shipmentRepo.getInspectionShipments(
        inspectionOrderId,
      );
      final updated = Map<String, List<ShipmentTrackingModel>>.from(
        state.inspectionShipmentsByOrder,
      );
      updated[inspectionOrderId] = list;
      state = state.copyWith(inspectionShipmentsByOrder: updated);
      return list;
    } catch (_) {
      return state.inspectionShipmentsByOrder[inspectionOrderId] ?? const [];
    }
  }

  Future<bool> confirmOrder(String orderId) async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      await _repo.confirmOrder(orderId);
      await loadOrders(status: state.selectedStatus);
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
      return false;
    }
  }

  Future<bool> readyForPickup(String orderId) async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      await _repo.readyForPickup(orderId);
      await loadOrders(status: state.selectedStatus);
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
      return false;
    }
  }

  /// Synchronized with Web FE `createSellerOrderActions.ts`:
  /// Marks order ready-for-pickup and creates/rebooks Lalamove `SELLER_TO_BUYER` shipment.
  Future<ShipmentTrackingModel?> readyForPickupAndCreateShipment(
    SellerOrderModel order,
  ) async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      if (order.sellerReadyAt == null) {
        await _repo.readyForPickup(order.id);
      }
      ShipmentTrackingModel? createdShipment;
      if (!order.isAtCenterInspection) {
        final existing = await _shipmentRepo.getOrderShipments(order.id);
        final active = existing
            .where((s) => !s.isReturnLeg && !s.isInterruptedOrRebookable)
            .lastOrNull;
        if (active != null) {
          createdShipment = active;
        } else {
          createdShipment = await _shipmentRepo.createOrderShipment(
            order.id,
            requestId: const Uuid().v4(),
            leg: 'SELLER_TO_BUYER',
            reason: order.hasInspection
                ? 'Giao hàng đã qua kiểm định tại nhà Đạt chuẩn cho người mua'
                : 'Giao hàng cho người mua qua Lalamove',
          );
        }
      }
      await loadOrders(status: state.selectedStatus);
      return createdShipment;
    } on AppException catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.message);
      return null;
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
      return null;
    }
  }

  /// Creates Leg 1 (`SELLER_TO_CENTER`) Lalamove shipment for Hub inspection orders.
  Future<ShipmentTrackingModel?> createHubInboundShipment(
    String inspectionOrderId,
  ) async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final shipment = await _shipmentRepo.createInspectionShipment(
        inspectionOrderId,
        requestId: const Uuid().v4(),
        leg: 'SELLER_TO_CENTER',
        reason: 'Bàn giao kiện hàng đến Trung tâm Kiểm định thẩm định',
      );
      ref.invalidate(sellerInspectionOrderProvider(inspectionOrderId));
      await loadInspectionShipments(inspectionOrderId);
      await loadOrders(status: state.selectedStatus);
      return shipment;
    } on AppException catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.message);
      return null;
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
      return null;
    }
  }

  Future<bool> respondInspection(
    String orderId, {
    required String action,
    bool? sellerConsentZin,
    String? rejectionReason,
    String? counterFeePayer,
    int? counterBuyerFeePercent,
    String? counterOrderType,
  }) async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      await _repo.respondInspectionRequest(
        orderId,
        action: action,
        sellerConsentZin: sellerConsentZin,
        rejectionReason: rejectionReason,
        counterFeePayer: counterFeePayer,
        counterBuyerFeePercent: counterBuyerFeePercent,
        counterOrderType: counterOrderType,
      );
      ref.invalidate(sellerInspectionOrderProvider(orderId));
      await loadOrders(status: state.selectedStatus);
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
      return false;
    }
  }

  Future<bool> payInspectionFee(
    String orderId, {
    String? preListingQuoteId,
  }) async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      await _repo.payInspectionFee(
        orderId,
        preListingQuoteId: preListingQuoteId,
      );
      ref.invalidate(sellerInspectionOrderProvider(orderId));
      await loadOrders(status: state.selectedStatus);
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
      return false;
    }
  }

  Future<bool> scheduleAppointment(
    String orderId, {
    required DateTime scheduledAt,
    required String shift,
    String? note,
  }) async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      await _repo.scheduleAppointment(
        orderId,
        scheduledAt: scheduledAt,
        shift: shift,
        note: note,
      );
      ref.invalidate(sellerInspectionOrderProvider(orderId));
      await loadOrders(status: state.selectedStatus);
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
      return false;
    }
  }

  Future<bool> acceptAppointmentCounter(String orderId) async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      await _repo.acceptAppointmentCounter(orderId);
      ref.invalidate(sellerInspectionOrderProvider(orderId));
      await loadOrders(status: state.selectedStatus);
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
      return false;
    }
  }

  Future<String?> fetchHomeCheckInCode(String orderId) async {
    try {
      final res = await _repo.getOrCreateHomeCheckInCode(orderId);
      final code = res['code']?.toString() ?? '';
      if (code.isNotEmpty) {
        final updated = Map<String, String>.from(state.homeCheckInCodes);
        updated[orderId] = code;
        state = state.copyWith(homeCheckInCodes: updated);
      }
      return code;
    } catch (e) {
      state = state.copyWith(errorMessage: e.toString());
      return null;
    }
  }

  Future<bool> submitInspectionAppeal(
    String orderId, {
    required String reason,
    List<String>? evidenceUrls,
    List<String>? contestedItemIds,
    String? note,
  }) async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      await _repo.submitInspectionAppeal(
        orderId,
        reason: reason,
        evidenceUrls: evidenceUrls,
        contestedItemIds: contestedItemIds,
        note: note,
      );
      ref.invalidate(sellerInspectionOrderProvider(orderId));
      await loadOrders(status: state.selectedStatus);
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
      return false;
    }
  }

  Future<bool> acceptFailedInspection(String orderId) async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      await _repo.acceptFailedInspection(orderId);
      ref.invalidate(sellerInspectionOrderProvider(orderId));
      ref.invalidate(sellerInspectionReturnFeeProvider(orderId));
      await loadOrders(status: state.selectedStatus);
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
      return false;
    }
  }

  Future<InspectionReturnFeeModel?> payInspectionReturnFee(
    String orderId, {
    required double maxAmount,
  }) async {
    state = state.copyWith(errorMessage: null);
    try {
      final updated = await _repo.payInspectionReturnFee(
        orderId,
        maxAmount: maxAmount,
      );
      ref.invalidate(sellerInspectionReturnFeeProvider(orderId));
      ref.invalidate(sellerInspectionOrderProvider(orderId));
      ref.invalidate(sellerWalletNotifierProvider);
      return updated;
    } on AppException catch (e) {
      state = state.copyWith(errorMessage: e.message);
      return null;
    } catch (_) {
      state = state.copyWith(
        errorMessage:
            'Không thể nộp cước hoàn từ ví lúc này. Vui lòng kiểm tra lại số dư ví.',
      );
      return null;
    }
  }

  Future<bool> markAsShipped(String orderId) async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      await _repo.markAsShipped(orderId);
      await loadOrders(status: state.selectedStatus);
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
      return false;
    }
  }

  Future<bool> cancelOrder(
    String orderId, [
    String reasonCode = 'SELLER_CANNOT_FULFILL',
  ]) async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      await _repo.cancelOrder(orderId, reasonCode);
      await loadOrders(status: state.selectedStatus);
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
      return false;
    }
  }
}

final orderListNotifierProvider =
    NotifierProvider<OrderListNotifier, OrderListState>(OrderListNotifier.new);
