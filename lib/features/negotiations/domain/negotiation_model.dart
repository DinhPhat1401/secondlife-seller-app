class NegotiationModel {
  final String id;
  final String postId;
  final String postTitle;
  final String? buyerId;
  final String buyerName;
  final String? sellerId;
  final double offeredPrice;
  final double? originalPrice;
  final String status;
  final String? createdAt;
  final String? expiredAt;
  final String? productImageUrl;
  final String proposedByRole;

  const NegotiationModel({
    required this.id,
    required this.postId,
    required this.postTitle,
    this.buyerId,
    this.buyerName = 'Người mua',
    this.sellerId,
    required this.offeredPrice,
    this.originalPrice,
    required this.status,
    this.createdAt,
    this.expiredAt,
    this.productImageUrl,
    this.proposedByRole = 'BUYER',
  });

  bool get isPending => status.toUpperCase() == 'PENDING';
  bool get isAccepted => status.toUpperCase() == 'ACCEPTED';
  bool get isRejected => status.toUpperCase() == 'REJECTED';
  bool get isCancelled => status.toUpperCase() == 'CANCELLED';
  bool get isCompleted => status.toUpperCase() == 'COMPLETED';
  bool get isExpired => status.toUpperCase() == 'EXPIRED';

  DateTime? get expiredAtLocal =>
      expiredAt != null ? DateTime.tryParse(expiredAt!)?.toLocal() : null;

  bool get isEffectivelyExpired =>
      isExpired ||
      (expiredAtLocal != null && DateTime.now().isAfter(expiredAtLocal!));

  double? get discountPercentage {
    if (originalPrice != null && originalPrice! > 0) {
      final diff = originalPrice! - offeredPrice;
      if (diff > 0) {
        return (diff / originalPrice!) * 100;
      }
    }
    return null;
  }

  static double? _parseNullableDouble(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString());
  }

  factory NegotiationModel.fromJson(Map<String, dynamic> json) {
    final rawRole = json['proposedByRole']?.toString().trim();
    return NegotiationModel(
      id: json['id']?.toString() ?? '',
      postId: json['postId']?.toString() ?? '',
      postTitle: json['postTitle']?.toString() ?? json['title']?.toString() ?? '',
      buyerId: json['buyerId']?.toString(),
      buyerName: json['buyerName']?.toString() ??
          json['buyer']?['fullName']?.toString() ??
          json['buyer']?['name']?.toString() ??
          '',
      sellerId: json['sellerId']?.toString(),
      offeredPrice: _parseNullableDouble(json['offeredPrice']) ?? 0.0,
      originalPrice: _parseNullableDouble(json['originalPrice'] ?? json['postPrice']),
      status: json['status']?.toString().toUpperCase() ?? 'PENDING',
      createdAt: json['createdAt']?.toString(),
      expiredAt: (json['expiredAt'] ?? json['expiresAt'])?.toString(),
      productImageUrl: json['productImageUrl']?.toString() ?? json['thumbnailUrl']?.toString(),
      proposedByRole:
          (rawRole != null && rawRole.isNotEmpty) ? rawRole.toUpperCase() : 'BUYER',
    );
  }

  NegotiationModel copyWith({
    String? id,
    String? postId,
    String? postTitle,
    String? buyerId,
    String? buyerName,
    String? sellerId,
    double? offeredPrice,
    double? originalPrice,
    String? status,
    String? createdAt,
    String? expiredAt,
    String? productImageUrl,
    String? proposedByRole,
  }) {
    return NegotiationModel(
      id: id ?? this.id,
      postId: postId ?? this.postId,
      postTitle: postTitle ?? this.postTitle,
      buyerId: buyerId ?? this.buyerId,
      buyerName: buyerName ?? this.buyerName,
      sellerId: sellerId ?? this.sellerId,
      offeredPrice: offeredPrice ?? this.offeredPrice,
      originalPrice: originalPrice ?? this.originalPrice,
      status: status ?? this.status,
      createdAt: createdAt ?? this.createdAt,
      expiredAt: expiredAt ?? this.expiredAt,
      productImageUrl: productImageUrl ?? this.productImageUrl,
      proposedByRole: proposedByRole ?? this.proposedByRole,
    );
  }
}
