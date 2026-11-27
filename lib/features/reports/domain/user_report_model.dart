class SellerUserReportModel {
  const SellerUserReportModel({
    required this.id,
    required this.reasonCode,
    this.postTitle,
    this.description = '',
    required this.status,
    this.postId,
    this.orderId,
    this.evidenceUrls = const [],
    this.responsibleParty,
    this.decisionReason,
    this.resolutionAction,
    this.refundAmount,
    this.returnShipmentId,
    this.refundedAt,
    this.sellerResponseDeadlineAt,
    this.sellerRespondedAt,
    this.createdAt,
    this.resolvedAt,
  });

  final String id;
  final String? postId;
  final String? orderId;
  final String? postTitle;
  final String reasonCode;
  final String description;
  final String status;
  final List<String> evidenceUrls;
  final String? responsibleParty;
  final String? decisionReason;
  final String? resolutionAction;
  final double? refundAmount;
  final String? returnShipmentId;
  final DateTime? refundedAt;
  final DateTime? sellerResponseDeadlineAt;
  final DateTime? sellerRespondedAt;
  final DateTime? createdAt;
  final DateTime? resolvedAt;

  bool get canSellerRespond =>
      status == 'OPEN' &&
      sellerRespondedAt == null &&
      (sellerResponseDeadlineAt == null ||
          sellerResponseDeadlineAt!.isAfter(DateTime.now()));

  factory SellerUserReportModel.fromJson(Map<String, dynamic> json) {
    DateTime? parseDate(String key) =>
        DateTime.tryParse(json[key]?.toString() ?? '')?.toLocal();

    final rawEvidence =
        json['buyerEvidenceUrls'] ?? json['evidenceUrls'] ?? const [];

    return SellerUserReportModel(
      id: json['id']?.toString() ?? '',
      postId: json['postId']?.toString(),
      orderId: json['orderId']?.toString(),
      postTitle: json['postTitle']?.toString(),
      reasonCode: json['reasonCode']?.toString() ?? 'OTHER',
      description: json['description']?.toString() ?? '',
      status: json['status']?.toString() ?? 'OPEN',
      evidenceUrls: (rawEvidence is List ? rawEvidence : const [])
          .map((value) => value.toString())
          .where((v) => v.trim().isNotEmpty)
          .toList(growable: false),
      responsibleParty: json['responsibleParty']?.toString(),
      decisionReason: json['decisionReason']?.toString(),
      resolutionAction: json['resolutionAction']?.toString(),
      refundAmount: (json['refundAmount'] as num?)?.toDouble(),
      returnShipmentId: json['returnShipmentId']?.toString(),
      refundedAt: parseDate('refundedAt'),
      sellerResponseDeadlineAt: parseDate('sellerResponseDeadlineAt'),
      sellerRespondedAt: parseDate('sellerRespondedAt'),
      createdAt: parseDate('createdAt'),
      resolvedAt: parseDate('resolvedAt'),
    );
  }
}
