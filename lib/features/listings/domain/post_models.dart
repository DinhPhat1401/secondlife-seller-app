enum ApplianceCondition {
  brandNew(
    'NEW',
    'Mới 100% (chưa sử dụng)',
    'Nguyên hộp, chưa qua sử dụng, còn đầy đủ tem mác và phụ kiện.',
  ),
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
      case 'NEW':
        return ApplianceCondition.brandNew;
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

class ValuationEvidenceItemModel {
  final String sourceTier;
  final String title;
  final double? priceMin;
  final double? priceMax;
  final double? referencePrice;
  final String sourceName;
  final String? sourceUrl;
  final DateTime? recordedAt;
  final double? similarityScore;

  const ValuationEvidenceItemModel({
    required this.sourceTier,
    required this.title,
    this.priceMin,
    this.priceMax,
    this.referencePrice,
    required this.sourceName,
    this.sourceUrl,
    this.recordedAt,
    this.similarityScore,
  });

  String get sourceTierLabel {
    switch (sourceTier.toUpperCase()) {
      case 'INTERNAL_COMPARABLE':
        return 'Giao dịch nội sàn';
      case 'ADMIN_BENCHMARK':
        return 'Chuẩn giá RAG hệ thống';
      case 'WEB_GROUNDING':
        return 'Nguồn thị trường web';
      default:
        return 'Nguồn tham chiếu';
    }
  }

  factory ValuationEvidenceItemModel.fromJson(Map<String, dynamic> json) {
    return ValuationEvidenceItemModel(
      sourceTier: (json['sourceTier'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      priceMin: (json['priceMin'] as num?)?.toDouble(),
      priceMax: (json['priceMax'] as num?)?.toDouble(),
      referencePrice: (json['referencePrice'] as num?)?.toDouble(),
      sourceName: (json['sourceName'] ?? '').toString(),
      sourceUrl: json['sourceUrl']?.toString(),
      recordedAt: json['recordedAt'] != null
          ? DateTime.tryParse(json['recordedAt'].toString())
          : null,
      similarityScore: (json['similarityScore'] as num?)?.toDouble(),
    );
  }
}

class AiPriceEstimationModel {
  final double estimatedPrice;
  final double priceMin;
  final double priceMax;
  final double confidence;
  final String reasoning;
  final String currency;
  final String? confidenceLevel;
  final int? confidenceScore;
  final String? pricingRegime;
  final bool abstained;
  final bool guardrailApplied;
  final String? guardrailNote;
  final String? evidenceSummary;
  final int comparableCount;
  final int benchmarkCount;
  final int webSourceCount;
  final List<ValuationEvidenceItemModel> evidences;

  const AiPriceEstimationModel({
    this.estimatedPrice = 0.0,
    this.priceMin = 0.0,
    this.priceMax = 0.0,
    this.confidence = 0.0,
    this.reasoning = '',
    this.currency = 'VND',
    this.confidenceLevel,
    this.confidenceScore,
    this.pricingRegime,
    this.abstained = false,
    this.guardrailApplied = false,
    this.guardrailNote,
    this.evidenceSummary,
    this.comparableCount = 0,
    this.benchmarkCount = 0,
    this.webSourceCount = 0,
    this.evidences = const [],
  });

  bool get hasEvidenceMetadata =>
      confidenceLevel != null ||
      pricingRegime != null ||
      abstained ||
      (guardrailNote != null && guardrailNote!.isNotEmpty) ||
      (evidenceSummary != null && evidenceSummary!.isNotEmpty) ||
      comparableCount > 0 ||
      benchmarkCount > 0 ||
      webSourceCount > 0 ||
      evidences.isNotEmpty;

  String get confidenceLevelLabel {
    switch ((confidenceLevel ?? '').toUpperCase()) {
      case 'HIGH':
        return 'Cao';
      case 'MEDIUM':
        return 'Trung bình';
      case 'LOW':
        return 'Thấp';
      case 'INSUFFICIENT_DATA':
        return 'Chưa đủ dữ liệu';
      default:
        return 'Tham khảo';
    }
  }

  String get pricingRegimeLabel {
    switch ((pricingRegime ?? 'STANDARD_DEPRECIATION').toUpperCase()) {
      case 'MARKET_INDEXED':
        return 'Theo giá thị trường';
      case 'APPRECIATING_OR_COLLECTIBLE':
        return 'Hàng sưu tầm / Có thể tăng giá';
      default:
        return 'Khấu hao chuẩn';
    }
  }

  factory AiPriceEstimationModel.fromJson(Map<String, dynamic> json) {
    final payload = (json['data'] is Map<String, dynamic>)
        ? json['data'] as Map<String, dynamic>
        : json;
    final rawEvidences = payload['evidences'];
    final parsedEvidences = rawEvidences is List
        ? rawEvidences
            .whereType<Map>()
            .map(
              (e) => ValuationEvidenceItemModel.fromJson(
                Map<String, dynamic>.from(e),
              ),
            )
            .toList()
        : const <ValuationEvidenceItemModel>[];

    int readInt(String key) {
      final v = payload[key];
      if (v is num) return v.toInt();
      if (v is String) return int.tryParse(v) ?? 0;
      return 0;
    }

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
      confidenceLevel: payload['confidenceLevel']?.toString(),
      confidenceScore: (payload['confidenceScore'] as num?)?.toInt(),
      pricingRegime: payload['pricingRegime']?.toString(),
      abstained: payload['abstained'] == true,
      guardrailApplied: payload['guardrailApplied'] == true,
      guardrailNote: payload['guardrailNote']?.toString(),
      evidenceSummary: payload['evidenceSummary']?.toString(),
      comparableCount: readInt('comparableCount'),
      benchmarkCount: readInt('benchmarkCount'),
      webSourceCount: readInt('webSourceCount'),
      evidences: parsedEvidences,
    );
  }
}

/// Web FE parity helpers for embedding/stripping optional original purchase
/// price inside `description` (`<!--sl_orig_price:5000000-->`).
final RegExp _origPriceTagRegex = RegExp(
  r'\s*<!--\s*sl_orig_price:(\d+)\s*-->\s*',
);

String stripOriginalPriceTag(String description) {
  return description.replaceAll(_origPriceTagRegex, '').trim();
}

double extractOriginalPriceFromDescription(String description) {
  final match = _origPriceTagRegex.firstMatch(description);
  if (match == null) return 0.0;
  return double.tryParse(match.group(1) ?? '') ?? 0.0;
}

String attachOriginalPriceTag(String description, double originalPriceVnd) {
  final cleaned = stripOriginalPriceTag(description);
  if (originalPriceVnd >= 1000 && originalPriceVnd <= 1000000000) {
    final rounded = originalPriceVnd.round();
    return cleaned.isEmpty
        ? '<!--sl_orig_price:$rounded-->'
        : '$cleaned\n<!--sl_orig_price:$rounded-->';
  }
  return cleaned;
}

/// Web FE `shippingService.ts` parity: parses positive decimal string (`.` or `,`)
/// into base integer (grams or cm) in `[1, 2147483647]`.
int? parseParcelBaseInteger(String raw, int decimalPlaces) {
  final normalized = raw.trim().replaceAll(',', '.');
  if (!RegExp(r'^\d+(?:\.\d+)?$').hasMatch(normalized)) return null;
  final parts = normalized.split('.');
  final whole = parts[0];
  final fraction = parts.length > 1 ? parts[1] : '';
  if (fraction.length > decimalPlaces &&
      RegExp(r'[1-9]').hasMatch(fraction.substring(decimalPlaces))) {
    return null;
  }
  final digits = fraction
      .substring(0, fraction.length < decimalPlaces ? fraction.length : decimalPlaces)
      .padRight(decimalPlaces, '0');
  final value = int.tryParse('$whole$digits');
  if (value == null || value < 1 || value > 2147483647) return null;
  return value;
}

String formatParcelFromBaseInteger(int value, int decimalPlaces) {
  if (value <= 0) return '';
  if (decimalPlaces <= 0) return value.toString();
  int factor = 1;
  for (var i = 0; i < decimalPlaces; i++) {
    factor *= 10;
  }
  final whole = value ~/ factor;
  final frac = (value % factor)
      .toString()
      .padLeft(decimalPlaces, '0')
      .replaceFirst(RegExp(r'0+$'), '');
  return frac.isEmpty ? '$whole' : '$whole.$frac';
}

String formatVehicleTypeLabel(String? raw) {
  final code = (raw ?? '').trim().toUpperCase();
  if (code.isEmpty) return 'Xe vận chuyển';
  switch (code) {
    case 'MOTORCYCLE':
    case 'BIKE':
    case 'MOTORBIKE':
      return 'Xe máy';
    case 'WALKER':
      return 'Giao hàng đi bộ';
    case 'SEDAN':
    case 'CAR':
      return 'Xe ô tô';
    case 'VAN':
      return 'Xe Van';
    case 'VAN_500':
    case 'LD_VAN_500':
      return 'Xe Van 500kg';
    case 'VAN_1000':
    case 'LD_VAN_1000':
      return 'Xe Van 1 tấn';
    case 'PICKUP':
      return 'Xe bán tải';
    case 'TRUCK':
      return 'Xe tải';
    case 'TRUCK_500':
    case 'LD_TRUCK_500':
    case 'TRUCK_500_KG':
    case 'TRUCK500':
      return 'Xe tải 500kg';
    case 'TRUCK_1000':
    case 'LD_TRUCK_1000':
    case 'TRUCK_1000_KG':
    case 'TRUCK1000':
      return 'Xe tải 1 tấn';
    case 'TRUCK_1500':
    case 'LD_TRUCK_1500':
    case 'TRUCK_1500_KG':
      return 'Xe tải 1,5 tấn';
    case 'TRUCK_2000':
    case 'LD_TRUCK_2000':
    case 'TRUCK_2000_KG':
      return 'Xe tải 2 tấn';
    default:
      final match = RegExp(r'(VAN|TRUCK)[_\s-]*(\d+)').firstMatch(code);
      if (match != null) {
        final kind = match.group(1) == 'VAN' ? 'Xe Van' : 'Xe tải';
        final kg = int.tryParse(match.group(2)!);
        if (kg != null && kg >= 1000 && kg % 1000 == 0) {
          return '$kind ${kg ~/ 1000} tấn';
        }
        if (kg != null) {
          return '$kind ${kg}kg';
        }
      }
      if (code.contains('VAN')) return 'Xe Van';
      if (code.contains('TRUCK')) return 'Xe tải';
      if (code.contains('MOTOR') || code.contains('BIKE')) return 'Xe máy';
      return 'Xe vận chuyển';
  }
}

class ShippingVehicleLimitModel {
  final String serviceType;
  final String description;
  final int minWeightGram;
  final int maxWeightGram;
  final int maxLengthCm;
  final int maxWidthCm;
  final int maxHeightCm;

  const ShippingVehicleLimitModel({
    required this.serviceType,
    this.description = '',
    this.minWeightGram = 1,
    required this.maxWeightGram,
    required this.maxLengthCm,
    required this.maxWidthCm,
    required this.maxHeightCm,
  });

  String get serviceTypeLabel => formatVehicleTypeLabel(serviceType);

  factory ShippingVehicleLimitModel.fromJson(Map<String, dynamic> json) {
    return ShippingVehicleLimitModel(
      serviceType: json['serviceType']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      minWeightGram: (json['minWeightGram'] as num?)?.toInt() ?? 1,
      maxWeightGram: (json['maxWeightGram'] as num?)?.toInt() ?? 0,
      maxLengthCm: (json['maxLengthCm'] as num?)?.toInt() ?? 0,
      maxWidthCm: (json['maxWidthCm'] as num?)?.toInt() ?? 0,
      maxHeightCm: (json['maxHeightCm'] as num?)?.toInt() ?? 0,
    );
  }
}

class ShippingVehicleCatalogModel {
  final String provider;
  final int minDimensionCm;
  final bool allowLengthWidthSwap;
  final bool keepUpright;
  final String? cityName;
  final List<ShippingVehicleLimitModel> vehicles;

  const ShippingVehicleCatalogModel({
    this.provider = 'LALAMOVE',
    this.minDimensionCm = 1,
    this.allowLengthWidthSwap = true,
    this.keepUpright = true,
    this.cityName,
    this.vehicles = const [],
  });

  factory ShippingVehicleCatalogModel.fromJson(Map<String, dynamic> json) {
    final data = json['data'] is Map<String, dynamic>
        ? json['data'] as Map<String, dynamic>
        : json;
    final rawCities = data['cities'];
    String? firstCityName;
    final parsedVehicles = <ShippingVehicleLimitModel>[];
    if (rawCities is List && rawCities.isNotEmpty) {
      final firstCity = rawCities.first;
      if (firstCity is Map<String, dynamic>) {
        firstCityName = firstCity['name']?.toString();
        final rawVehicles = firstCity['vehicles'];
        if (rawVehicles is List) {
          parsedVehicles.addAll(
            rawVehicles
                .whereType<Map<String, dynamic>>()
                .map(ShippingVehicleLimitModel.fromJson),
          );
        }
      }
    }
    return ShippingVehicleCatalogModel(
      provider: data['provider']?.toString() ?? 'LALAMOVE',
      minDimensionCm: (data['minDimensionCm'] as num?)?.toInt() ?? 1,
      allowLengthWidthSwap: data['allowLengthWidthSwap'] != false,
      keepUpright: data['keepUpright'] != false,
      cityName: firstCityName,
      vehicles: parsedVehicles,
    );
  }

  bool isValidParcel(ShippingPackageModel parcel) {
    return parcel.weightGrams >= 1 &&
        parcel.weightGrams <= 2147483647 &&
        parcel.lengthCm >= minDimensionCm &&
        parcel.widthCm >= minDimensionCm &&
        parcel.heightCm >= minDimensionCm &&
        parcel.lengthCm <= 2147483647 &&
        parcel.widthCm <= 2147483647 &&
        parcel.heightCm <= 2147483647 &&
        parcel.lengthCm >= parcel.widthCm;
  }

  bool fitsVehicle(
    ShippingPackageModel parcel,
    ShippingVehicleLimitModel vehicle,
  ) {
    if (!isValidParcel(parcel)) return false;
    if (parcel.weightGrams < vehicle.minWeightGram ||
        parcel.weightGrams > vehicle.maxWeightGram ||
        parcel.heightCm > vehicle.maxHeightCm) {
      return false;
    }
    final normal =
        parcel.lengthCm <= vehicle.maxLengthCm &&
        parcel.widthCm <= vehicle.maxWidthCm;
    final swapped =
        allowLengthWidthSwap &&
        parcel.lengthCm <= vehicle.maxWidthCm &&
        parcel.widthCm <= vehicle.maxLengthCm;
    return normal || swapped;
  }

  List<ShippingVehicleLimitModel> fittingVehicles(ShippingPackageModel parcel) {
    return vehicles.where((v) => fitsVehicle(parcel, v)).toList();
  }

  ShippingVehicleLimitModel? suggestVehicle(ShippingPackageModel parcel) {
    final fitting = fittingVehicles(parcel);
    if (fitting.isEmpty) return null;
    return fitting.reduce(
      (best, next) =>
          next.maxWeightGram < best.maxWeightGram ? next : best,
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
      weightGrams:
          (json['weightGrams'] ?? json['weight'] as num?)?.toInt() ?? 1000,
      lengthCm: (json['lengthCm'] ?? json['length'] as num?)?.toInt() ?? 20,
      widthCm: (json['widthCm'] ?? json['width'] as num?)?.toInt() ?? 20,
      heightCm: (json['heightCm'] ?? json['height'] as num?)?.toInt() ?? 20,
    );
  }

  /// Legacy JSON keys kept for backward compatibility with existing tests.
  Map<String, dynamic> toJson() => {
    'packageWeightGrams': weightGrams,
    'packageLengthCm': lengthCm,
    'packageWidthCm': widthCm,
    'packageHeightCm': heightCm,
  };

  /// Exact Backend `ShippingParcel` DTO keys for `PUT /api/v1/posts/{id}/shipping-package`.
  Map<String, dynamic> toShippingParcelJson() => {
    'weight': weightGrams,
    'length': lengthCm,
    'width': widthCm,
    'height': heightCm,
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

  bool get isExpired =>
      expiresAt != null && expiresAt!.isBefore(DateTime.now());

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
  final double? creditShortfall;
  final String? message;
  final String? reviewReason;
  final List<String> duplicateMatches;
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
    this.creditShortfall,
    this.message,
    this.reviewReason,
    this.duplicateMatches = const [],
    this.inspectionOrderId,
    this.inspectionThreshold,
    this.inspectionPolicyVersion,
    this.nextAction,
  });

  bool get needsPreListingInspection =>
      inspectionRequired ||
      status.toUpperCase() == 'PENDING_INSPECTION' ||
      status.toUpperCase() == 'READY_TO_PUBLISH' ||
      const {
        'SELECT_INSPECTION_METHOD',
        'PAY_INSPECTION_FEE',
        'TRACK_INSPECTION',
        'TRACK_INSPECTION_RETURN',
      }.contains(nextAction?.toUpperCase());

  bool get isRejected => status.toUpperCase() == 'REJECTED';
  bool get isInsufficientCredit =>
      status.toUpperCase() == 'INSUFFICIENT_CREDIT';
  bool get isPendingReview => status.toUpperCase() == 'PENDING';

  factory PostSubmitResponseModel.fromJson(Map<String, dynamic> json) {
    final rawDuplicates = json['duplicateMatches'];
    final duplicates = rawDuplicates is List
        ? rawDuplicates.map((e) => e.toString()).toList()
        : const <String>[];
    return PostSubmitResponseModel(
      id: json['id']?.toString() ?? '',
      status: json['status']?.toString() ?? 'ACTIVE',
      inspectionRequired: json['inspectionRequired'] == true,
      inspectionFee: (json['inspectionFee'] as num?)?.toDouble(),
      shippingFee: (json['shippingFee'] as num?)?.toDouble(),
      creditShortfall: (json['creditShortfall'] as num?)?.toDouble(),
      message: json['message']?.toString(),
      reviewReason:
          (json['reviewReason'] ?? json['rejectionReason'])?.toString(),
      duplicateMatches: duplicates,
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
  inactive('INACTIVE', 'Đang tạm ngừng bán'),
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
      case 'INACTIVE':
        return ListingStatus.inactive;
      case 'ACTIVE':
        return ListingStatus.active;
      default:
        return ListingStatus.active;
    }
  }
}

class SellerListingItemModel {
  final String id;
  final String? categoryId;
  final String? itemId;
  final String? brand;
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
    this.categoryId,
    this.itemId,
    this.brand,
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

  PostSellerActionsModel get effectiveSellerActions =>
      sellerActions ??
      PostSellerActionsModel(
        editContent:
            !listingCreditCharged &&
            (status == ListingStatus.draft || status == ListingStatus.rejected),
        updateShippingPackage:
            status == ListingStatus.active ||
            status == ListingStatus.draft ||
            status == ListingStatus.rejected ||
            status == ListingStatus.pendingInspection,
        reclassifyItem: false,
      );

  String get cleanDescription => stripOriginalPriceTag(description);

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
      categoryId: json['categoryId']?.toString(),
      itemId: json['itemId']?.toString(),
      brand: json['brand']?.toString(),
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
    String? categoryId,
    String? itemId,
    String? brand,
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
      categoryId: categoryId ?? this.categoryId,
      itemId: itemId ?? this.itemId,
      brand: brand ?? this.brand,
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
