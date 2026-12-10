import 'dart:convert';

enum OrderStatus {
  pendingPayment('PENDING_PAYMENT', 'Chờ người mua thanh toán'),
  pending('PENDING', 'Chờ xác nhận'),
  pendingFinalPayment('PENDING_FINAL_PAYMENT', 'Chờ trả tiền sau kiểm định'),
  confirmed('CONFIRMED', 'Đã xác nhận'),
  shipping('SHIPPING', 'Đang vận chuyển'),
  delivered('DELIVERED', 'Đã giao thành công'),
  expired('EXPIRED', 'Hết hạn thanh toán'),
  cancelled('CANCELLED', 'Đã hủy'),
  unknown('UNKNOWN', 'Không xác định');

  final String code;
  final String label;

  const OrderStatus(this.code, this.label);

  static OrderStatus fromString(String? val) {
    switch (val?.trim().toUpperCase()) {
      case 'PENDING':
      case 'PROCESSING':
        return OrderStatus.pending;
      case 'PENDING_PAYMENT':
      case 'AWAITING_PAYMENT':
        return OrderStatus.pendingPayment;
      case 'PENDING_FINAL_PAYMENT':
        return OrderStatus.pendingFinalPayment;
      case 'CONFIRMED':
        return OrderStatus.confirmed;
      case 'SHIPPING':
      case 'SHIPPED':
        return OrderStatus.shipping;
      case 'DELIVERED':
      case 'COMPLETED':
        return OrderStatus.delivered;
      case 'EXPIRED':
        return OrderStatus.expired;
      case 'CANCELLED':
      case 'CANCELED':
        return OrderStatus.cancelled;
      default:
        return OrderStatus.unknown;
    }
  }
}

class DeliveryAddressModel {
  final String name;
  final String phone;
  final String address;
  final String? wardName;
  final String? provinceName;

  const DeliveryAddressModel({
    required this.name,
    required this.phone,
    required this.address,
    this.wardName,
    this.provinceName,
  });

  factory DeliveryAddressModel.fromJson(Map<String, dynamic> json) {
    return DeliveryAddressModel(
      name: json['name'] ?? json['recipientName'] ?? '',
      phone: json['phone'] ?? json['recipientPhone'] ?? '',
      address: json['address'] ?? json['detailAddress'] ?? '',
      wardName: json['wardName'],
      provinceName: json['provinceName'],
    );
  }

  String get fullAddressText {
    final parts = [
      address,
      wardName,
      provinceName,
    ].where((p) => p != null && p.isNotEmpty).toList();
    return parts.join(', ');
  }
}

class SellerCommissionPreviewModel {
  final double rate;
  final double platformCommission;
  final double sellerPayout;

  const SellerCommissionPreviewModel({
    required this.rate,
    required this.platformCommission,
    required this.sellerPayout,
  });

  factory SellerCommissionPreviewModel.fromJson(Map<String, dynamic> json) {
    return SellerCommissionPreviewModel(
      rate: (json['rate'] as num?)?.toDouble() ?? 0.0,
      platformCommission: (json['platformCommission'] as num?)?.toDouble() ?? 0.0,
      sellerPayout: (json['sellerPayout'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class SellerOrderReturnInfo {
  final String? orderId;
  final String? reportId;
  final String? shipmentId;
  final String? shipmentStatus;
  final String? orderCode;
  final DateTime? refundedAt;

  const SellerOrderReturnInfo({
    this.orderId,
    this.reportId,
    this.shipmentId,
    this.shipmentStatus,
    this.orderCode,
    this.refundedAt,
  });

  factory SellerOrderReturnInfo.fromJson(Map<String, dynamic> json) {
    return SellerOrderReturnInfo(
      orderId: json['orderId']?.toString(),
      reportId: json['reportId']?.toString(),
      shipmentId: json['shipmentId']?.toString(),
      shipmentStatus: json['shipmentStatus']?.toString(),
      orderCode: json['orderCode']?.toString(),
      refundedAt: DateTime.tryParse(json['refundedAt']?.toString() ?? ''),
    );
  }
}

class SellerOrderModel {
  final String id;
  final String? orderNumber;
  final String? postId;
  final String postTitle;
  final String? postThumbnail;
  final String buyerId;
  final String buyerName;
  final String buyerPhone;
  final DeliveryAddressModel? deliveryAddress;
  final double itemPrice;
  final double shippingFee;
  final double platformFee;
  final double netPayout;
  final OrderStatus status;
  final String rawStatus;
  final String? escrowStatus;
  final String? cancelReason;
  final String? cancelledBy;
  final bool hasActiveDispute;
  final DateTime? sellerConfirmedAt;
  final DateTime? sellerReadyAt;
  final DateTime? confirmationDeadline;
  final DateTime? finalPaymentDeadline;
  final DateTime? carrierPickedUpAt;
  final DateTime? shippingDeliveredAt;
  final bool hasInspection;
  final String? inspectionOrderType;
  final String? linkedInspectionId;
  final String? shipmentId;
  final String? createdAt;
  final String? updatedAt;
  final SellerCommissionPreviewModel? commissionPreview;
  final SellerOrderReturnInfo? orderReturn;

  const SellerOrderModel({
    required this.id,
    this.orderNumber,
    this.postId,
    required this.postTitle,
    this.postThumbnail,
    required this.buyerId,
    required this.buyerName,
    required this.buyerPhone,
    this.deliveryAddress,
    required this.itemPrice,
    this.shippingFee = 0.0,
    this.platformFee = 0.0,
    required this.netPayout,
    required this.status,
    this.rawStatus = '',
    this.escrowStatus,
    this.cancelReason,
    this.cancelledBy,
    this.hasActiveDispute = false,
    this.sellerConfirmedAt,
    this.sellerReadyAt,
    this.confirmationDeadline,
    this.finalPaymentDeadline,
    this.carrierPickedUpAt,
    this.shippingDeliveredAt,
    this.hasInspection = false,
    this.inspectionOrderType,
    this.linkedInspectionId,
    this.shipmentId,
    this.createdAt,
    this.updatedAt,
    this.commissionPreview,
    this.orderReturn,
  });

  static DeliveryAddressModel? _parseDeliveryAddress(dynamic raw) {
    if (raw == null) return null;
    if (raw is Map<String, dynamic>) {
      return DeliveryAddressModel.fromJson(raw);
    }
    if (raw is Map) {
      return DeliveryAddressModel.fromJson(Map<String, dynamic>.from(raw));
    }
    final str = raw.toString().trim();
    if (str.isEmpty) return null;
    if (str.startsWith('{') && str.endsWith('}')) {
      try {
        final decoded = jsonDecode(str);
        if (decoded is Map) {
          return DeliveryAddressModel.fromJson(
            Map<String, dynamic>.from(decoded),
          );
        }
      } catch (_) {}
    }
    return DeliveryAddressModel(name: '', phone: '', address: str);
  }

  factory SellerOrderModel.fromJson(Map<String, dynamic> json) {
    final commissionPreview = json['sellerCommissionPreview'] is Map
        ? SellerCommissionPreviewModel.fromJson(
            Map<String, dynamic>.from(json['sellerCommissionPreview'] as Map),
          )
        : null;
    final itemPrice =
        (json['finalPrice'] as num?)?.toDouble() ??
        (json['itemPrice'] as num?)?.toDouble() ??
        (json['totalPaid'] as num?)?.toDouble() ??
        (json['totalAmount'] as num?)?.toDouble() ??
        (json['price'] as num?)?.toDouble() ??
        0.0;
    final platformFee =
        commissionPreview?.platformCommission ??
        (json['platformFee'] as num?)?.toDouble() ??
        (json['commissionFee'] as num?)?.toDouble() ??
        0.0;
    final shippingFee = (json['shippingFee'] as num?)?.toDouble() ?? 0.0;
    final netPayout =
        commissionPreview?.sellerPayout ??
        (json['netPayout'] as num?)?.toDouble() ??
        (itemPrice - platformFee);

    return SellerOrderModel(
      id: json['id']?.toString() ?? '',
      orderNumber: (json['orderNumber'] ?? json['code'])?.toString(),
      postId: json['postId']?.toString(),
      postTitle:
          (json['postTitle'] ??
                  json['productTitle'] ??
                  json['listingTitle'] ??
                  '')
              .toString(),
      postThumbnail:
          (json['postThumbnail'] ??
                  json['postImageUrl'] ??
                  json['productImageUrl'] ??
                  json['imageUrl'])
              ?.toString(),
      buyerId: json['buyerId']?.toString() ?? '',
      buyerName: (json['buyerName'] ?? json['recipientName'] ?? '').toString(),
      buyerPhone:
          (json['buyerPhone'] ?? json['recipientPhone'] ?? '').toString(),
      deliveryAddress: _parseDeliveryAddress(json['deliveryAddress']),
      itemPrice: itemPrice,
      shippingFee: shippingFee,
      platformFee: platformFee,
      netPayout: netPayout,
      status: OrderStatus.fromString(json['status']?.toString()),
      rawStatus: (json['status']?.toString() ?? '').trim(),
      escrowStatus: json['escrowStatus']?.toString(),
      cancelReason:
          (json['cancelReason'] ??
                  json['cancellationReason'] ??
                  json['reasonCode'])
              ?.toString(),
      cancelledBy: json['cancelledBy']?.toString(),
      hasActiveDispute: json['hasActiveDispute'] == true,
      sellerConfirmedAt: DateTime.tryParse(
        json['sellerConfirmedAt']?.toString() ?? '',
      ),
      sellerReadyAt: DateTime.tryParse(json['sellerReadyAt']?.toString() ?? ''),
      confirmationDeadline: DateTime.tryParse(
        json['confirmationDeadline']?.toString() ?? '',
      ),
      finalPaymentDeadline: DateTime.tryParse(
        json['finalPaymentDeadline']?.toString() ?? '',
      ),
      carrierPickedUpAt: DateTime.tryParse(
        json['carrierPickedUpAt']?.toString() ?? '',
      ),
      shippingDeliveredAt: DateTime.tryParse(
        json['shippingDeliveredAt']?.toString() ?? '',
      ),
      hasInspection: json['hasInspection'] as bool? ?? false,
      inspectionOrderType: json['inspectionOrderType']?.toString(),
      linkedInspectionId: json['linkedInspectionId']?.toString(),
      shipmentId: json['shipmentId']?.toString(),
      createdAt: json['createdAt']?.toString() ?? '',
      updatedAt: json['updatedAt']?.toString(),
      commissionPreview: commissionPreview,
      orderReturn: json['orderReturn'] is Map
          ? SellerOrderReturnInfo.fromJson(
              Map<String, dynamic>.from(json['orderReturn'] as Map),
            )
          : null,
    );
  }

  factory SellerOrderModel.fromFeedItem(Map<String, dynamic> feedItem) {
    final orderJson = Map<String, dynamic>.from(
      (feedItem['order'] as Map<String, dynamic>?) ?? const {},
    );
    if (feedItem['buyerName'] != null) {
      orderJson['buyerName'] = feedItem['buyerName'];
    }
    if (feedItem['postImageUrl'] != null) {
      orderJson['postImageUrl'] = feedItem['postImageUrl'];
    }
    if (feedItem['sellerCommissionPreview'] != null) {
      orderJson['sellerCommissionPreview'] =
          feedItem['sellerCommissionPreview'];
    }
    orderJson['hasActiveDispute'] = feedItem['hasActiveDispute'] ?? orderJson['hasActiveDispute'];
    if (feedItem['orderReturn'] != null) {
      orderJson['orderReturn'] = feedItem['orderReturn'];
    }
    final inspection = feedItem['inspection'];
    if (inspection is Map) {
      orderJson['hasInspection'] = true;
      orderJson['inspectionOrderType'] ??= inspection['orderType'];
      orderJson['linkedInspectionId'] ??= inspection['id'];
    }
    return SellerOrderModel.fromJson(orderJson);
  }

  bool get isPendingFinalPayment => status == OrderStatus.pendingFinalPayment;
  bool get isAtCenterInspection =>
      inspectionOrderType?.toUpperCase() == 'AT_CENTER';
  bool get isCompletedReleased =>
      rawStatus.toUpperCase() == 'COMPLETED' ||
      escrowStatus?.toUpperCase() == 'RELEASED';
  bool get isSellerCancelled {
    final reason = (cancelReason ?? '').toUpperCase();
    final by = (cancelledBy ?? '').toUpperCase();
    return by == 'SELLER' || reason.startsWith('SELLER_');
  }

  /// True ONLY when an inspection order expired or was forfeited due to
  /// buyer missing the final payment deadline — never for regular orders
  /// without inspection or seller-cancelled orders.
  bool get isExpiredOrForfeited {
    if (!hasInspection) return false;
    if (status == OrderStatus.expired) return true;
    if (status == OrderStatus.cancelled) {
      if (isSellerCancelled) return false;
      final reason = (cancelReason ?? '').toUpperCase();
      final escrow = (escrowStatus ?? '').toUpperCase();
      return reason.contains('EXPIRED') ||
          reason.contains('FORFEIT') ||
          reason.contains('FINAL_PAYMENT') ||
          escrow == 'FORFEITED' ||
          (finalPaymentDeadline != null &&
              finalPaymentDeadline!.isBefore(DateTime.now()));
    }
    return false;
  }
  bool get canSellerConfirm =>
      (status == OrderStatus.pending || status == OrderStatus.confirmed) &&
      status != OrderStatus.pendingPayment &&
      status != OrderStatus.pendingFinalPayment &&
      (escrowStatus == null || escrowStatus!.toUpperCase() == 'HELD') &&
      sellerConfirmedAt == null;
  bool get canSellerDispatchDirect =>
      !hasActiveDispute &&
      !isAtCenterInspection &&
      sellerConfirmedAt != null &&
      status != OrderStatus.shipping &&
      status != OrderStatus.delivered &&
      status != OrderStatus.cancelled &&
      status != OrderStatus.expired &&
      shippingDeliveredAt == null &&
      (escrowStatus == null ||
          escrowStatus!.toUpperCase() == 'HELD' ||
          escrowStatus!.toUpperCase() == 'FROZEN');
  bool get canMarkReadyForPickup =>
      canSellerDispatchDirect && sellerReadyAt == null;
}

List<String> parseEvidencePhotosFromNote(String? note) {
  if (note == null || note.isEmpty) return const [];
  final match = RegExp(r'\[Photos:\s*(\[[\s\S]*?\])\]').firstMatch(note);
  if (match == null) return const [];
  try {
    final decoded = jsonDecode(match.group(1)!);
    if (decoded is List) {
      return decoded
          .whereType<String>()
          .where((s) => s.trim().isNotEmpty)
          .toList();
    }
  } catch (_) {}
  return const [];
}

class SellerInspectionOrderModel {
  final String id;
  final String postId;
  final String? preListingQuoteId;
  final String? inspectionScope;
  final String postTitle;
  final List<String> postImageUrls;
  final double postPrice;
  final String buyerId;
  final String buyerName;
  final String? buyerEmail;
  final String? buyerPhone;
  final String? buyerAddress;
  final String sellerId;
  final String? sellerName;
  final String? sellerPhone;
  final String? sellerAddress;
  final String? inspectorId;
  final String? inspectorName;
  final String? inspectorPhone;
  final String? inspectorAvatarUrl;
  final String orderType; // 'AT_HOME' | 'AT_CENTER'
  final String feePayer; // 'BUYER_PAYS' | 'SELLER_PAYS' | 'SPLIT_50_50'
  final int? buyerFeePercent;
  final int? previousBuyerFeePercent;
  final String status;
  final String? customerStatus;
  final String? note;

  // Fee & Reserve Fields
  final double inspectionFee;
  final double shippingFee;
  final double? travelDistanceKm;
  final double? travelFee;
  final double returnShippingReserveFee;
  final double? returnTopUpCollected;
  final double atCenterTotalFee;
  final double? buyerCommitmentDeposit;
  final double? initialDepositPaid;
  final double buyerFeeShare;
  final double sellerFeeShare;

  // Payment & Settlement Timestamps
  final DateTime? approvalDeadline;
  final DateTime? paymentDeadline;
  final DateTime? buyerPaidAt;
  final DateTime? sellerPaidAt;
  final DateTime? feeSettledAt;
  final DateTime? finalPaymentDeadline;
  final DateTime? finalPaymentPaidAt;
  final double? finalItemPrice;
  final double? finalShippingFee;
  final String? linkedOrderId;

  // AT_HOME Check-in & Schedule
  final DateTime? appointmentScheduledAt;
  final String? appointmentShift;
  final String? appointmentNote;
  final String? appointmentStatus;
  final DateTime? counterScheduledAt;
  final String? counterShift;
  final String? counterNote;
  final String? appointmentRejectionReason;
  final String? homeCheckInCode;
  final DateTime? homeCheckedInAt;

  // Inspection Result & Evidence
  final double? conditionScore;
  final String? conditionGrade;
  final String? tamperSealId;
  final String? barcode;
  final String? checklistResultJson;
  final List<String> evidencePhotoUrls;
  final String? videoProofUrl;
  final String? unboxingVideoUrl;

  // Appeal Fields
  final String?
  appealStatus; // 'NONE' | 'PENDING_REVIEW' | 'UPHELD' | 'OVERTURNED'
  final String? appealReason;
  final DateTime? appealDeadline;
  final bool? reputationPenaltyApplied;
  final int? reputationPenaltyPoints;

  // Inspection Center Metadata
  final String? inspectionCenterId;
  final String? inspectionCenterName;
  final String? inspectionCenterAddress;
  final String? inspectionCenterPhone;

  final DateTime? createdAt;
  final DateTime? updatedAt;
  final DateTime? completedAt;

  const SellerInspectionOrderModel({
    required this.id,
    required this.postId,
    this.preListingQuoteId,
    this.inspectionScope,
    required this.postTitle,
    this.postImageUrls = const [],
    this.postPrice = 0.0,
    required this.buyerId,
    required this.buyerName,
    this.buyerEmail,
    this.buyerPhone,
    this.buyerAddress,
    required this.sellerId,
    this.sellerName,
    this.sellerPhone,
    this.sellerAddress,
    this.inspectorId,
    this.inspectorName,
    this.inspectorPhone,
    this.inspectorAvatarUrl,
    required this.orderType,
    required this.feePayer,
    this.buyerFeePercent,
    this.previousBuyerFeePercent,
    required this.status,
    this.customerStatus,
    this.note,
    this.inspectionFee = 0.0,
    this.shippingFee = 0.0,
    this.travelDistanceKm,
    this.travelFee,
    this.returnShippingReserveFee = 0.0,
    this.returnTopUpCollected,
    this.atCenterTotalFee = 0.0,
    this.buyerCommitmentDeposit,
    this.initialDepositPaid,
    this.buyerFeeShare = 0.0,
    this.sellerFeeShare = 0.0,
    this.approvalDeadline,
    this.paymentDeadline,
    this.buyerPaidAt,
    this.sellerPaidAt,
    this.feeSettledAt,
    this.finalPaymentDeadline,
    this.finalPaymentPaidAt,
    this.finalItemPrice,
    this.finalShippingFee,
    this.linkedOrderId,
    this.appointmentScheduledAt,
    this.appointmentShift,
    this.appointmentNote,
    this.appointmentStatus,
    this.counterScheduledAt,
    this.counterShift,
    this.counterNote,
    this.appointmentRejectionReason,
    this.homeCheckInCode,
    this.homeCheckedInAt,
    this.conditionScore,
    this.conditionGrade,
    this.tamperSealId,
    this.barcode,
    this.checklistResultJson,
    this.evidencePhotoUrls = const [],
    this.videoProofUrl,
    this.unboxingVideoUrl,
    this.appealStatus,
    this.appealReason,
    this.appealDeadline,
    this.reputationPenaltyApplied,
    this.reputationPenaltyPoints,
    this.inspectionCenterId,
    this.inspectionCenterName,
    this.inspectionCenterAddress,
    this.inspectionCenterPhone,
    this.createdAt,
    this.updatedAt,
    this.completedAt,
  });

  static double _parseDouble(dynamic val) {
    if (val == null) return 0.0;
    if (val is num) return val.toDouble();
    return double.tryParse(val.toString()) ?? 0.0;
  }

  static DateTime? _parseDate(dynamic val) {
    if (val == null) return null;
    return DateTime.tryParse(val.toString());
  }

  factory SellerInspectionOrderModel.fromJson(Map<String, dynamic> json) {
    final rawPhotos =
        json['evidencePhotoUrls'] ??
        json['proofPhotos'] ??
        json['inspectorPhotos'];
    List<String> photos = [];
    if (rawPhotos is List) {
      photos = rawPhotos
          .whereType<String>()
          .where((s) => s.trim().isNotEmpty)
          .toList();
    }
    if (photos.isEmpty) {
      photos = parseEvidencePhotosFromNote(json['note']?.toString());
    }

    final rawImages =
        json['postImageUrls'] ?? json['postImages'] ?? json['images'];
    List<String> postImages = [];
    if (rawImages is List) {
      postImages = rawImages
          .whereType<String>()
          .where((s) => s.trim().isNotEmpty)
          .toList();
    } else if (json['postThumbnail'] != null) {
      postImages = [json['postThumbnail'].toString()];
    }

    final inspFee = _parseDouble(
      json['inspectionFee'] ?? json['baseInspectionFee'],
    );
    final shipFee = _parseDouble(
      json['shippingFee'] ?? json['shippingToCenterFee'],
    );
    final reserveFee = _parseDouble(json['returnShippingReserveFee']);
    final centerTotal = json['atCenterTotalFee'] != null
        ? _parseDouble(json['atCenterTotalFee'])
        : (inspFee + shipFee + reserveFee);

    return SellerInspectionOrderModel(
      id: json['id']?.toString() ?? '',
      postId: json['postId']?.toString() ?? '',
      preListingQuoteId: json['preListingQuoteId']?.toString(),
      inspectionScope: json['inspectionScope']?.toString(),
      postTitle:
          json['postTitle']?.toString() ??
          json['productTitle']?.toString() ??
          '',
      postImageUrls: postImages,
      postPrice: _parseDouble(
        json['postPrice'] ?? json['productPrice'] ?? json['price'],
      ),
      buyerId: json['buyerId']?.toString() ?? '',
      buyerName: json['buyerName']?.toString() ?? '',
      buyerEmail: json['buyerEmail']?.toString(),
      buyerPhone: json['buyerPhone']?.toString(),
      buyerAddress: json['buyerAddress']?.toString(),
      sellerId: json['sellerId']?.toString() ?? '',
      sellerName: json['sellerName']?.toString(),
      sellerPhone: json['sellerPhone']?.toString(),
      sellerAddress: json['sellerAddress']?.toString(),
      inspectorId: json['inspectorId']?.toString(),
      inspectorName: json['inspectorName']?.toString(),
      inspectorPhone: json['inspectorPhone']?.toString(),
      inspectorAvatarUrl: json['inspectorAvatarUrl']?.toString(),
      orderType: json['orderType']?.toString() ?? 'AT_CENTER',
      feePayer: json['feePayer']?.toString() ?? 'BUYER_PAYS',
      buyerFeePercent: (json['buyerFeePercent'] as num?)?.toInt(),
      previousBuyerFeePercent: (json['previousBuyerFeePercent'] as num?)?.toInt(),
      status: json['status']?.toString() ?? 'WAITING_SELLER_APPROVAL',
      customerStatus: json['customerStatus']?.toString(),
      note: json['note']?.toString(),
      inspectionFee: inspFee,
      shippingFee: shipFee,
      travelDistanceKm: json['travelDistanceKm'] != null
          ? _parseDouble(json['travelDistanceKm'])
          : null,
      travelFee: json['travelFee'] != null
          ? _parseDouble(json['travelFee'])
          : null,
      returnShippingReserveFee: reserveFee,
      returnTopUpCollected: json['returnTopUpCollected'] != null
          ? _parseDouble(json['returnTopUpCollected'])
          : null,
      atCenterTotalFee: centerTotal,
      buyerCommitmentDeposit: json['buyerCommitmentDeposit'] != null
          ? _parseDouble(json['buyerCommitmentDeposit'])
          : null,
      initialDepositPaid: json['initialDepositPaid'] != null
          ? _parseDouble(json['initialDepositPaid'])
          : null,
      buyerFeeShare: _parseDouble(json['buyerFeeShare']),
      sellerFeeShare: _parseDouble(json['sellerFeeShare']),
      approvalDeadline: _parseDate(json['approvalDeadline']),
      paymentDeadline: _parseDate(json['paymentDeadline']),
      buyerPaidAt: _parseDate(json['buyerPaidAt']),
      sellerPaidAt: _parseDate(json['sellerPaidAt']),
      feeSettledAt: _parseDate(json['feeSettledAt']),
      finalPaymentDeadline: _parseDate(json['finalPaymentDeadline']),
      finalPaymentPaidAt: _parseDate(json['finalPaymentPaidAt']),
      finalItemPrice: json['finalItemPrice'] != null
          ? _parseDouble(json['finalItemPrice'])
          : null,
      finalShippingFee: json['finalShippingFee'] != null
          ? _parseDouble(json['finalShippingFee'])
          : null,
      linkedOrderId: json['linkedOrderId']?.toString(),
      appointmentScheduledAt: _parseDate(json['appointmentScheduledAt']),
      appointmentShift: json['appointmentShift']?.toString(),
      appointmentNote: json['appointmentNote']?.toString(),
      appointmentStatus: json['appointmentStatus']?.toString(),
      counterScheduledAt: _parseDate(json['counterScheduledAt']),
      counterShift: json['counterShift']?.toString(),
      counterNote: json['counterNote']?.toString(),
      appointmentRejectionReason:
          json['appointmentRejectionReason']?.toString(),
      homeCheckInCode: json['homeCheckInCode']?.toString(),
      homeCheckedInAt: _parseDate(json['homeCheckedInAt']),
      conditionScore: json['conditionScore'] != null
          ? _parseDouble(json['conditionScore'])
          : null,
      conditionGrade: json['conditionGrade']?.toString(),
      tamperSealId: json['tamperSealId']?.toString(),
      barcode: json['barcode']?.toString(),
      checklistResultJson: json['checklistResultJson']?.toString(),
      evidencePhotoUrls: photos,
      videoProofUrl: json['videoProofUrl']?.toString(),
      unboxingVideoUrl: json['unboxingVideoUrl']?.toString(),
      appealStatus: json['appealStatus']?.toString() ?? 'NONE',
      appealReason: json['appealReason']?.toString(),
      appealDeadline: _parseDate(json['appealDeadline']),
      reputationPenaltyApplied: json['reputationPenaltyApplied'] as bool?,
      reputationPenaltyPoints:
          (json['reputationPenaltyPoints'] as num?)?.toInt(),
      inspectionCenterId: json['inspectionCenterId']?.toString(),
      inspectionCenterName: json['inspectionCenterName']?.toString(),
      inspectionCenterAddress: json['inspectionCenterAddress']?.toString(),
      inspectionCenterPhone: json['inspectionCenterPhone']?.toString(),
      createdAt: _parseDate(json['createdAt']),
      updatedAt: _parseDate(json['updatedAt']),
      completedAt: _parseDate(json['completedAt']),
    );
  }

  bool get isAtCenter => orderType.toUpperCase() == 'AT_CENTER';
  bool get isAtHome => orderType.toUpperCase() == 'AT_HOME';
  bool get isPreListing =>
      inspectionScope?.toUpperCase() == 'PRE_LISTING' ||
      (preListingQuoteId != null && preListingQuoteId!.isNotEmpty);
  bool get canSellerRespond => status == 'WAITING_SELLER_APPROVAL';
  bool get canCreateHubInboundShipment =>
      isAtCenter && status.toUpperCase() == 'CONFIRMED_PENDING_DISPATCH';
  bool get hasCounterAppointment =>
      appointmentStatus?.toUpperCase() == 'COUNTERED_BY_CENTER' &&
      counterScheduledAt != null;
  bool get isAppointmentRejected =>
      appointmentStatus?.toUpperCase() == 'REJECTED';
  bool get canScheduleAppointment =>
      isAtHome &&
      const ['CONFIRMED_PENDING_DISPATCH', 'DISPATCHED', 'SCHEDULED']
          .contains(status) &&
      (appointmentStatus == null ||
          appointmentStatus!.isEmpty ||
          appointmentStatus == 'REJECTED' ||
          appointmentStatus == 'COUNTERED_BY_CENTER');
  String get appointmentShiftLabel {
    switch (appointmentShift?.toUpperCase()) {
      case 'MORNING':
        return 'Ca sáng (08:30 - 12:00)';
      case 'AFTERNOON':
        return 'Ca chiều (13:30 - 17:30)';
      default:
        return 'Theo lịch hẹn';
    }
  }
  bool get isPaymentDeadlineExpired =>
      paymentDeadline != null && paymentDeadline!.isBefore(DateTime.now());
  bool get isSellerFeePaymentPending =>
      status == 'WAITING_FEE_PAYMENT' &&
      sellerFeeShare > 0 &&
      sellerPaidAt == null &&
      !isPaymentDeadlineExpired;
  bool get homeCheckInExpired {
    final appointment = appointmentScheduledAt;
    return isAtHome &&
        homeCheckedInAt == null &&
        appointment != null &&
        DateTime.now().isAfter(appointment.add(const Duration(minutes: 30)));
  }

  bool get canRequestHomeCheckInCode =>
      isAtHome &&
      homeCheckedInAt == null &&
      appointmentStatus?.toUpperCase() == 'CONFIRMED' &&
      appointmentScheduledAt != null &&
      inspectorId?.isNotEmpty == true &&
      !homeCheckInExpired &&
      const {'DISPATCHED', 'SCHEDULED'}.contains(status);
  bool get canSellerAppeal =>
      status == 'FAILED' &&
      (appealStatus == null || appealStatus == 'NONE') &&
      appealDeadline != null &&
      appealDeadline!.isAfter(DateTime.now());

  String get feePayerLabel {
    if (buyerFeePercent != null) {
      final sellerPct = 100 - buyerFeePercent!;
      return 'Người mua $buyerFeePercent% / Người bán $sellerPct%';
    }
    switch (feePayer.toUpperCase()) {
      case 'BUYER_PAYS':
        return 'Người mua chịu toàn bộ';
      case 'SELLER_PAYS':
        return 'Người bán chịu toàn bộ';
      case 'SPLIT_50_50':
        return 'Chia đều 50 / 50';
      default:
        return 'Theo thỏa thuận';
    }
  }

  String get statusLabel {
    switch (status.toUpperCase()) {
      case 'WAITING_SELLER_APPROVAL':
        return 'Chờ bạn phê duyệt';
      case 'WAITING_BUYER_APPROVAL':
        return 'Chờ người mua xác nhận';
      case 'WAITING_FEE_PAYMENT':
        return 'Chờ nộp phí kiểm định';
      case 'CONFIRMED_PENDING_DISPATCH':
        return 'Đã đủ phí - Chờ gửi hàng';
      case 'DISPATCHED':
        return isAtHome ? 'Đã phân công kỹ thuật viên' : 'Đang chuyển tới trung tâm';
      case 'RECEIVED_AT_CENTER':
        return 'Trung tâm đã nhận hàng';
      case 'SCHEDULED':
        return 'Đã lên lịch hẹn';
      case 'INSPECTING':
        return 'Đang thực hiện kiểm định';
      case 'PASSED':
        return 'Kiểm định ĐẠT';
      case 'FAILED':
        return 'Kiểm định KHÔNG ĐẠT';
      case 'PAYMENT_EXPIRED':
        return 'Hết hạn thanh toán phí';
      case 'COMPLETED':
        return 'Hoàn tất kiểm định';
      case 'CANCELLED':
        return 'Đã hủy kiểm định';
      case 'DELIVERING_TO_BUYER':
        return 'Đang giao tới người mua';
      default:
        return 'Đang cập nhật';
    }
  }

  bool get isBuyerRejectedOrExpired {
    final cs = (customerStatus ?? '').toUpperCase();
    if (cs.contains('REJECT') || cs.contains('EXPIRED')) return true;
    final st = status.toUpperCase();
    if (st == 'PASSED' &&
        finalPaymentPaidAt == null &&
        finalPaymentDeadline != null &&
        finalPaymentDeadline!.isBefore(DateTime.now())) {
      return true;
    }
    return false;
  }

  bool get shouldCheckReturnFee {
    final st = status.toUpperCase();
    return isAtCenter &&
        id.isNotEmpty &&
        (st == 'FAILED' ||
            st == 'CANCELLED' ||
            st == 'PAYMENT_EXPIRED' ||
            isBuyerRejectedOrExpired ||
            feeSettledAt != null);
  }
}

class InspectionReturnFeeShareModel {
  final int percent;
  final double collected;
  final double outstanding;

  const InspectionReturnFeeShareModel({
    required this.percent,
    required this.collected,
    required this.outstanding,
  });

  factory InspectionReturnFeeShareModel.fromJson(Map<String, dynamic> json) {
    return InspectionReturnFeeShareModel(
      percent: (json['percent'] as num?)?.toInt() ?? 0,
      collected: (json['collected'] as num?)?.toDouble() ?? 0.0,
      outstanding: (json['outstanding'] as num?)?.toDouble() ?? 0.0,
    );
  }
}

class InspectionReturnFeeModel {
  final double? reserveFee;
  final double? quotedFee;
  final double? actualFee;
  final double? returnTopUpCollected;
  final InspectionReturnFeeShareModel buyer;
  final InspectionReturnFeeShareModel seller;

  const InspectionReturnFeeModel({
    this.reserveFee,
    this.quotedFee,
    this.actualFee,
    this.returnTopUpCollected,
    required this.buyer,
    required this.seller,
  });

  bool get hasAnyAdjustment =>
      quotedFee != null ||
      actualFee != null ||
      (returnTopUpCollected ?? 0) > 0 ||
      buyer.collected > 0 ||
      buyer.outstanding > 0 ||
      seller.collected > 0 ||
      seller.outstanding > 0;

  static InspectionReturnFeeModel? tryFromJson(dynamic raw) {
    if (raw is! Map) return null;
    final map = Map<String, dynamic>.from(raw);
    final payload = map['data'] is Map
        ? Map<String, dynamic>.from(map['data'] as Map)
        : map;
    final buyerRaw = payload['buyer'];
    final sellerRaw = payload['seller'];
    if (buyerRaw is! Map || sellerRaw is! Map) return null;
    return InspectionReturnFeeModel(
      reserveFee: (payload['reserveFee'] as num?)?.toDouble(),
      quotedFee: (payload['quotedFee'] as num?)?.toDouble(),
      actualFee: (payload['actualFee'] as num?)?.toDouble(),
      returnTopUpCollected: (payload['returnTopUpCollected'] as num?)
          ?.toDouble(),
      buyer: InspectionReturnFeeShareModel.fromJson(
        Map<String, dynamic>.from(buyerRaw),
      ),
      seller: InspectionReturnFeeShareModel.fromJson(
        Map<String, dynamic>.from(sellerRaw),
      ),
    );
  }
}
