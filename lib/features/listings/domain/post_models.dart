enum ApplianceCondition {
  likeNew(
    'LIKE_NEW',
    'Như mới (Rất ít dùng, đầy đủ phụ kiện)',
    'Ngoại hình sáng đẹp như mới, tem niêm phong còn nguyên.',
  ),
  usedGood(
    'USED_GOOD',
    'Tốt (Có xước nhẹ, hoạt động tốt)',
    'Có vài vết xước nhỏ trong quá trình sử dụng, động cơ êm ái.',
  ),
  usedFair(
    'USED_FAIR',
    'Khá (Đã dùng nhiều, chức năng ổn)',
    'Ngoại hình ngả màu theo thời gian nhưng máy chạy bền bỉ.',
  );

  final String code;
  final String label;
  final String description;

  const ApplianceCondition(this.code, this.label, this.description);

  static ApplianceCondition fromCode(String? code) {
    switch (code?.toUpperCase()) {
      case 'LIKE_NEW':
        return ApplianceCondition.likeNew;
      case 'USED_FAIR':
        return ApplianceCondition.usedFair;
      case 'USED_GOOD':
      default:
        return ApplianceCondition.usedGood;
    }
  }
}

class PostInitResponseModel {
  final String postId;
  final String aiSessionId;
  final String initialMessage;
  final List<String> suggestedQuestions;
  final String? visualReport;

  const PostInitResponseModel({
    required this.postId,
    required this.aiSessionId,
    required this.initialMessage,
    this.suggestedQuestions = const [],
    this.visualReport,
  });

  factory PostInitResponseModel.fromJson(Map<String, dynamic> json) {
    List<String> questions = [];
    if (json['suggestedQuestions'] is List) {
      questions = (json['suggestedQuestions'] as List)
          .map((q) => q.toString())
          .where((q) => q.trim().isNotEmpty)
          .toList();
    }
    final initialMessage =
        (json['initialMessage'] ?? json['aiInitialMessage'])?.toString() ?? '';
    // Some API responses embed the interview questions and answer examples in
    // the initial markdown message instead of returning suggestedQuestions.
    if (questions.isEmpty) {
      questions = RegExp(r'\*\*[^*]*\?[^*]*\*\*(?:\s*\([^)]*\))?', dotAll: true)
          .allMatches(initialMessage)
          .map((match) => match.group(0)!.trim())
          .toList();
    }
    if (questions.isEmpty && initialMessage.contains('?')) {
      final normalized = initialMessage
          .replaceAllMapped(RegExp(r'\)\s+(?=[A-ZÀ-Ỵ0-9*#])'), (_) => ')\n')
          .replaceAllMapped(RegExp(r'\?\s+(?=[A-ZÀ-Ỵ0-9*#])'), (_) => '?\n');
      questions = normalized
          .split('\n')
          .map(
            (line) =>
                line.trim().replaceFirst(RegExp(r'^[-*•]?\s*\d+[.)]\s*'), ''),
          )
          .where((line) => line.length > 5 && line.contains('?'))
          .toList();
      if (questions.isEmpty) {
        questions = normalized
            .split('?')
            .map((part) => part.trim())
            .where((part) => part.length > 10)
            .map((part) => '$part?')
            .toList();
      }
    }

    return PostInitResponseModel(
      postId: json['postId']?.toString() ?? '',
      aiSessionId: (json['aiSessionId'] ?? json['sessionId'])?.toString() ?? '',
      initialMessage: initialMessage,
      suggestedQuestions: questions,
      visualReport: (json['visualReport'] ?? json['aiDescription'])?.toString(),
    );
  }
}

class PostFinalizeResponseModel {
  final String? title;
  final String description;
  final double? suggestedPrice;

  const PostFinalizeResponseModel({
    this.title,
    required this.description,
    this.suggestedPrice,
  });

  factory PostFinalizeResponseModel.fromJson(Map<String, dynamic> json) {
    final payload = (json['data'] is Map<String, dynamic>)
        ? json['data'] as Map<String, dynamic>
        : json;
    final desc =
        (payload['description'] ??
                payload['finalDescription'] ??
                payload['content'] ??
                '')
            .toString();
    return PostFinalizeResponseModel(
      title: payload['title']?.toString(),
      description: desc,
      suggestedPrice: (payload['suggestedPrice'] as num?)?.toDouble(),
    );
  }
}

class AiChatMessageModel {
  final String id;
  final bool isUser;
  final String content;
  final DateTime timestamp;

  const AiChatMessageModel({
    required this.id,
    required this.isUser,
    required this.content,
    required this.timestamp,
  });
}

class AiPriceEstimationModel {
  final double estimatedPrice;
  final double priceMin;
  final double priceMax;
  final double confidence;
  final String reasoning;
  final String currency;

  const AiPriceEstimationModel({
    this.estimatedPrice = 0.0,
    this.priceMin = 0.0,
    this.priceMax = 0.0,
    this.confidence = 0.0,
    this.reasoning = '',
    this.currency = 'VND',
  });

  factory AiPriceEstimationModel.fromJson(Map<String, dynamic> json) {
    final payload = (json['data'] is Map<String, dynamic>)
        ? json['data'] as Map<String, dynamic>
        : json;
    return AiPriceEstimationModel(
      estimatedPrice:
          (payload['estimatedPrice'] ?? payload['suggestedPrice'] as num?)
              ?.toDouble() ??
          0.0,
      priceMin:
          (payload['priceMin'] ?? payload['fairPriceMin'] as num?)
              ?.toDouble() ??
          0.0,
      priceMax:
          (payload['priceMax'] ?? payload['fairPriceMax'] as num?)
              ?.toDouble() ??
          0.0,
      confidence: (payload['confidence'] as num?)?.toDouble() ?? 0.0,
      reasoning: (payload['reasoning'] ?? payload['expectedSellTime'] ?? '')
          .toString(),
      currency: payload['currency'] ?? 'VND',
    );
  }
}

class ShippingPackageModel {
  final int weightGrams;
  final int lengthCm;
  final int widthCm;
  final int heightCm;

  const ShippingPackageModel({
    this.weightGrams = 1000,
    this.lengthCm = 20,
    this.widthCm = 20,
    this.heightCm = 20,
  });

  factory ShippingPackageModel.fromJson(Map<String, dynamic> json) {
    return ShippingPackageModel(
      weightGrams: (json['weightGrams'] as num?)?.toInt() ?? 1000,
      lengthCm: (json['lengthCm'] as num?)?.toInt() ?? 20,
      widthCm: (json['widthCm'] as num?)?.toInt() ?? 20,
      heightCm: (json['heightCm'] as num?)?.toInt() ?? 20,
    );
  }

  Map<String, dynamic> toJson() => {
    'packageWeightGrams': weightGrams,
    'packageLengthCm': lengthCm,
    'packageWidthCm': widthCm,
    'packageHeightCm': heightCm,
  };
}

class HighValuePolicyModel {
  final double thresholdPrice;
  final String currency;
  final int version;

  const HighValuePolicyModel({
    required this.thresholdPrice,
    this.currency = 'VND',
    this.version = 1,
  });

  factory HighValuePolicyModel.fromJson(Map<String, dynamic> json) {
    final data = json['data'] is Map<String, dynamic>
        ? json['data'] as Map<String, dynamic>
        : json;
    final rawThreshold = data['thresholdPrice'];
    if (rawThreshold is! num) {
      throw const FormatException(
        'Chính sách ngưỡng kiểm định chưa có giá trị hợp lệ từ máy chủ.',
      );
    }
    return HighValuePolicyModel(
      thresholdPrice: rawThreshold.toDouble(),
      currency: data['currency']?.toString() ?? 'VND',
      version: (data['version'] as num?)?.toInt() ?? 1,
    );
  }
}

class PreListingQuoteModel {
  final String quoteId;
  final String? inspectionCenterId;
  final String? inspectionCenterName;
  final DateTime? expiresAt;
  final String orderType;
  final double baseInspectionFee;
  final double shippingFee;
  final double travelFee;
  final double returnShippingReserveFee;
  final double totalFee;

  const PreListingQuoteModel({
    required this.quoteId,
    this.inspectionCenterId,
    this.inspectionCenterName,
    this.expiresAt,
    required this.orderType,
    this.baseInspectionFee = 0.0,
    this.shippingFee = 0.0,
    this.travelFee = 0.0,
    this.returnShippingReserveFee = 0.0,
    this.totalFee = 0.0,
  });

  factory PreListingQuoteModel.fromJson(Map<String, dynamic> json) {
    final data = json['data'] is Map<String, dynamic>
        ? json['data'] as Map<String, dynamic>
        : json;
    final quote = data['quote'] is Map<String, dynamic>
        ? data['quote'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final orderType = data['orderType']?.toString() ?? 'AT_CENTER';
    final base = (quote['baseInspectionFee'] as num?)?.toDouble() ?? 0.0;
    final ship = (quote['shippingToCenterFee'] as num?)?.toDouble() ?? 0.0;
    final travel = (quote['travelFeeRoundTrip'] as num?)?.toDouble() ?? 0.0;
    final reserve =
        (quote['returnShippingReserveFee'] as num?)?.toDouble() ?? 0.0;
    final total = orderType == 'AT_HOME'
        ? ((quote['atHomeTotalFee'] as num?)?.toDouble() ?? (base + travel))
        : ((quote['atCenterTotalFee'] as num?)?.toDouble() ??
              (base + ship + reserve));
    return PreListingQuoteModel(
      quoteId: data['quoteId']?.toString() ?? '',
      inspectionCenterId:
          quote['inspectionCenterId']?.toString() ??
          data['inspectionCenterId']?.toString(),
      inspectionCenterName:
          quote['inspectionCenterName']?.toString() ??
          data['inspectionCenterName']?.toString(),
      expiresAt: DateTime.tryParse(data['expiresAt']?.toString() ?? ''),
      orderType: orderType,
      baseInspectionFee: base,
      shippingFee: ship,
      travelFee: travel,
      returnShippingReserveFee: reserve,
      totalFee: total,
    );
  }
}

class PostSellerActionsModel {
  final bool editContent;
  final bool updateShippingPackage;
  final bool reclassifyItem;

  const PostSellerActionsModel({
    this.editContent = false,
    this.updateShippingPackage = false,
    this.reclassifyItem = false,
  });

  factory PostSellerActionsModel.fromJson(Map<String, dynamic> json) {
    return PostSellerActionsModel(
      editContent: json['editContent'] == true,
      updateShippingPackage: json['updateShippingPackage'] == true,
      reclassifyItem: json['reclassifyItem'] == true,
    );
  }
}

class PostSubmitResponseModel {
  final String id;
  final String status;
  final bool inspectionRequired;
  final double? inspectionFee;
  final double? shippingFee;
  final String? message;
  final String? inspectionOrderId;
  final double? inspectionThreshold;
  final int? inspectionPolicyVersion;
  final String? nextAction;

  const PostSubmitResponseModel({
    required this.id,
    required this.status,
    this.inspectionRequired = false,
    this.inspectionFee,
    this.shippingFee,
    this.message,
    this.inspectionOrderId,
    this.inspectionThreshold,
    this.inspectionPolicyVersion,
    this.nextAction,
  });

  bool get needsPreListingInspection =>
      inspectionRequired || status.toUpperCase() == 'PENDING_INSPECTION';

  factory PostSubmitResponseModel.fromJson(Map<String, dynamic> json) {
    return PostSubmitResponseModel(
      id: json['id']?.toString() ?? '',
      status: json['status']?.toString() ?? 'ACTIVE',
      inspectionRequired: json['inspectionRequired'] == true,
      inspectionFee: (json['inspectionFee'] as num?)?.toDouble(),
      shippingFee: (json['shippingFee'] as num?)?.toDouble(),
      message: json['message']?.toString(),
      inspectionOrderId: json['inspectionOrderId']?.toString(),
      inspectionThreshold: (json['inspectionThreshold'] as num?)?.toDouble(),
      inspectionPolicyVersion: (json['inspectionPolicyVersion'] as num?)
          ?.toInt(),
      nextAction: json['nextAction']?.toString(),
    );
  }
}

enum ListingStatus {
  draft('DRAFT', 'Bản nháp'),
  pendingInspection('PENDING_INSPECTION', 'Chờ kiểm định'),
  readyToPublish('READY_TO_PUBLISH', 'Sẵn sàng đăng bán'),
  pending('PENDING', 'Chờ duyệt'),
  active('ACTIVE', 'Đang bán'),
  reserved('RESERVED', 'Đang giữ chỗ'),
  sold('SOLD', 'Đã bán'),
  rejected('REJECTED', 'Bị từ chối'),
  hidden('HIDDEN', 'Đã ẩn');

  final String code;
  final String label;

  const ListingStatus(this.code, this.label);

  static ListingStatus fromCode(String? code) {
    switch (code?.toUpperCase()) {
      case 'DRAFT':
        return ListingStatus.draft;
      case 'PENDING_INSPECTION':
      case 'PRE_LISTING_INSPECTION_PENDING':
        return ListingStatus.pendingInspection;
      case 'READY_TO_PUBLISH':
        return ListingStatus.readyToPublish;
      case 'PENDING':
      case 'PENDING_REVIEW':
        return ListingStatus.pending;
      case 'RESERVED':
      case 'ESCROW_HOLD':
      case 'PAYMENT_PENDING':
        return ListingStatus.reserved;
      case 'SOLD':
      case 'COMPLETED':
        return ListingStatus.sold;
      case 'REJECTED':
        return ListingStatus.rejected;
      case 'HIDDEN':
        return ListingStatus.hidden;
      case 'ACTIVE':
        return ListingStatus.active;
      default:
        return ListingStatus.active;
    }
  }
}

class SellerListingItemModel {
  final String id;
  final String title;
  final String description;
  final double price;
  final ApplianceCondition itemCondition;
  final List<String> imageUrls;
  final ListingStatus status;
  final String? rejectionReason;
  final bool listingCreditCharged;
  final double? aiSuggestedPrice;
  final int? shippingWeight;
  final int? shippingLength;
  final int? shippingWidth;
  final int? shippingHeight;
  final PostSellerActionsModel? sellerActions;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  const SellerListingItemModel({
    required this.id,
    required this.title,
    this.description = '',
    required this.price,
    this.itemCondition = ApplianceCondition.usedGood,
    this.imageUrls = const [],
    this.status = ListingStatus.active,
    this.rejectionReason,
    this.listingCreditCharged = false,
    this.aiSuggestedPrice,
    this.shippingWeight,
    this.shippingLength,
    this.shippingWidth,
    this.shippingHeight,
    this.sellerActions,
    this.createdAt,
    this.updatedAt,
  });

  String get primaryImageUrl {
    if (imageUrls.isNotEmpty && imageUrls.first.isNotEmpty) {
      return imageUrls.first;
    }
    return '';
  }

  factory SellerListingItemModel.fromJson(Map<String, dynamic> json) {
    List<String> images = [];
    if (json['imageUrls'] is List) {
      images = (json['imageUrls'] as List).map((e) => e.toString()).toList();
    } else if (json['images'] is List) {
      images = (json['images'] as List).map((e) => e.toString()).toList();
    }

    return SellerListingItemModel(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      price: (json['price'] as num?)?.toDouble() ?? 0.0,
      itemCondition: ApplianceCondition.fromCode(
        json['itemCondition']?.toString(),
      ),
      imageUrls: images,
      status: ListingStatus.fromCode(json['status']?.toString()),
      rejectionReason: json['rejectionReason']?.toString(),
      listingCreditCharged: json['listingCreditCharged'] == true,
      aiSuggestedPrice: (json['aiSuggestedPrice'] as num?)?.toDouble(),
      shippingWeight: (json['shippingWeight'] as num?)?.toInt(),
      shippingLength: (json['shippingLength'] as num?)?.toInt(),
      shippingWidth: (json['shippingWidth'] as num?)?.toInt(),
      shippingHeight: (json['shippingHeight'] as num?)?.toInt(),
      sellerActions: json['sellerActions'] is Map<String, dynamic>
          ? PostSellerActionsModel.fromJson(
              json['sellerActions'] as Map<String, dynamic>,
            )
          : null,
      createdAt: json['createdAt'] != null
          ? DateTime.tryParse(json['createdAt'].toString())
          : null,
      updatedAt: json['updatedAt'] != null
          ? DateTime.tryParse(json['updatedAt'].toString())
          : null,
    );
  }

  SellerListingItemModel copyWith({
    String? id,
    String? title,
    String? description,
    double? price,
    ApplianceCondition? itemCondition,
    List<String>? imageUrls,
    ListingStatus? status,
    String? rejectionReason,
    bool? listingCreditCharged,
    double? aiSuggestedPrice,
    int? shippingWeight,
    int? shippingLength,
    int? shippingWidth,
    int? shippingHeight,
    PostSellerActionsModel? sellerActions,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return SellerListingItemModel(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      price: price ?? this.price,
      itemCondition: itemCondition ?? this.itemCondition,
      imageUrls: imageUrls ?? this.imageUrls,
      status: status ?? this.status,
      rejectionReason: rejectionReason ?? this.rejectionReason,
      listingCreditCharged: listingCreditCharged ?? this.listingCreditCharged,
      aiSuggestedPrice: aiSuggestedPrice ?? this.aiSuggestedPrice,
      shippingWeight: shippingWeight ?? this.shippingWeight,
      shippingLength: shippingLength ?? this.shippingLength,
      shippingWidth: shippingWidth ?? this.shippingWidth,
      shippingHeight: shippingHeight ?? this.shippingHeight,
      sellerActions: sellerActions ?? this.sellerActions,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
