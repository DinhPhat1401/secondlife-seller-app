String policyTypeDisplayLabel(String policyType) {
  switch (policyType.toUpperCase()) {
    case 'TERMS_OF_SERVICE':
      return 'Điều khoản sử dụng';
    case 'SELLER_TERMS':
      return 'Điều khoản Người bán';
    case 'BUYER_TERMS':
      return 'Điều khoản Người mua';
    case 'INSPECTOR_TERMS':
      return 'Điều khoản Kiểm định viên';
    case 'PRIVACY_POLICY':
      return 'Chính sách bảo mật';
    default:
      return 'Chính sách hệ thống';
  }
}

String policyAudienceDisplayLabel(String audience) {
  switch (audience.toUpperCase()) {
    case 'ALL_USERS':
      return 'Tất cả người dùng';
    case 'SELLER':
      return 'Người bán';
    case 'BUYER':
      return 'Người mua';
    case 'INSPECTOR':
      return 'Kiểm định viên';
    case 'INSPECTION_CENTER':
      return 'Trung tâm kiểm định';
    case 'STAFF':
      return 'Nhân viên';
    default:
      return 'Người dùng hệ thống';
  }
}

String policyStatusDisplayLabel(String status) {
  switch (status.toUpperCase()) {
    case 'ACTIVE':
      return 'Đang hiệu lực';
    case 'SUPERSEDED':
      return 'Đã thay thế';
    case 'ARCHIVED':
      return 'Đã lưu trữ';
    case 'SCHEDULED':
      return 'Đã lên lịch';
    case 'DRAFT':
      return 'Bản nháp';
    default:
      return 'Đang cập nhật';
  }
}

class PolicyVersionModel {
  final String id;
  final String policyType;
  final String audience;
  final String language;
  final String title;
  final String version;
  final String contentMarkdown;
  final String contentHash;
  final String? changeSummary;
  final String status;
  final bool mandatoryAcceptance;
  final bool requiresReacceptance;
  final DateTime? publishedAt;
  final DateTime? effectiveAt;
  final DateTime? updatedAt;

  const PolicyVersionModel({
    required this.id,
    required this.policyType,
    this.audience = 'ALL_USERS',
    this.language = 'vi',
    required this.title,
    required this.version,
    required this.contentMarkdown,
    required this.contentHash,
    this.changeSummary,
    required this.status,
    this.mandatoryAcceptance = true,
    required this.requiresReacceptance,
    this.publishedAt,
    this.effectiveAt,
    this.updatedAt,
  });

  String get policyTypeLabel => policyTypeDisplayLabel(policyType);
  String get audienceLabel => policyAudienceDisplayLabel(audience);
  String get statusLabel => policyStatusDisplayLabel(status);
  bool get isActive => status.toUpperCase() == 'ACTIVE';

  factory PolicyVersionModel.fromJson(Map<String, dynamic> json) {
    final rawSummary = json['changeSummary']?.toString().trim();
    return PolicyVersionModel(
      id: (json['id'] ?? '').toString(),
      policyType: (json['policyType'] ?? 'TERMS_OF_SERVICE').toString(),
      audience: (json['audience'] ?? 'ALL_USERS').toString(),
      language: (json['language'] ?? 'vi').toString(),
      title: (json['title'] ?? 'Điều khoản sử dụng và Quy chế hoạt động SecondLife')
          .toString(),
      version: (json['version'] ?? '1.0.0').toString(),
      contentMarkdown: (json['contentMarkdown'] ?? '').toString(),
      contentHash: (json['contentHash'] ?? '').toString(),
      changeSummary: rawSummary != null && rawSummary.isNotEmpty ? rawSummary : null,
      status: (json['status'] ?? 'ACTIVE').toString(),
      mandatoryAcceptance: json['mandatoryAcceptance'] != false,
      requiresReacceptance: json['requiresReacceptance'] != false,
      publishedAt: parseDate(json['publishedAt']),
      effectiveAt: parseDate(json['effectiveAt']),
      updatedAt: parseDate(json['updatedAt']),
    );
  }

  static DateTime? parseDate(dynamic raw) {
    if (raw == null) return null;
    final text = raw.toString().trim();
    if (text.isEmpty) return null;
    return DateTime.tryParse(text)?.toLocal();
  }
}

class PolicyAcceptanceStatusModel {
  final String policyType;
  final String audience;
  final String language;
  final String activePolicyVersionId;
  final String activeVersion;
  final String activeTitle;
  final String? changeSummary;
  final DateTime? publishedAt;
  final DateTime? effectiveAt;
  final bool mandatoryAcceptance;
  final bool requiresReacceptance;
  final bool requiresAcceptance;
  final bool acceptedCurrentVersion;
  final DateTime? acceptedAt;
  final DateTime? lastConfirmedAt;
  final String? lastAcceptedVersion;
  final DateTime? lastAcceptedAt;

  const PolicyAcceptanceStatusModel({
    required this.policyType,
    this.audience = 'ALL_USERS',
    this.language = 'vi',
    required this.activePolicyVersionId,
    required this.activeVersion,
    required this.activeTitle,
    this.changeSummary,
    this.publishedAt,
    this.effectiveAt,
    this.mandatoryAcceptance = true,
    this.requiresReacceptance = true,
    required this.requiresAcceptance,
    required this.acceptedCurrentVersion,
    this.acceptedAt,
    this.lastConfirmedAt,
    this.lastAcceptedVersion,
    this.lastAcceptedAt,
  });

  String get policyTypeLabel => policyTypeDisplayLabel(policyType);
  String get audienceLabel => policyAudienceDisplayLabel(audience);
  bool get needsConsent => requiresAcceptance && !acceptedCurrentVersion;

  factory PolicyAcceptanceStatusModel.fromJson(Map<String, dynamic> json) {
    final rawSummary = json['changeSummary']?.toString().trim();
    return PolicyAcceptanceStatusModel(
      policyType: (json['policyType'] ?? 'TERMS_OF_SERVICE').toString(),
      audience: (json['audience'] ?? 'ALL_USERS').toString(),
      language: (json['language'] ?? 'vi').toString(),
      activePolicyVersionId:
          (json['activePolicyVersionId'] ?? json['policyVersionId'] ?? '')
              .toString(),
      activeVersion:
          (json['activeVersion'] ?? json['version'] ?? '').toString(),
      activeTitle: (json['activeTitle'] ?? json['title'] ?? '').toString(),
      changeSummary:
          rawSummary != null && rawSummary.isNotEmpty ? rawSummary : null,
      publishedAt: PolicyVersionModel.parseDate(json['publishedAt']),
      effectiveAt: PolicyVersionModel.parseDate(json['effectiveAt']),
      mandatoryAcceptance: json['mandatoryAcceptance'] != false,
      requiresReacceptance: json['requiresReacceptance'] != false,
      requiresAcceptance: json['requiresAcceptance'] == true,
      acceptedCurrentVersion: json['acceptedCurrentVersion'] == true,
      acceptedAt: PolicyVersionModel.parseDate(json['acceptedAt']),
      lastConfirmedAt: PolicyVersionModel.parseDate(json['lastConfirmedAt']),
      lastAcceptedVersion: json['lastAcceptedVersion']?.toString(),
      lastAcceptedAt: PolicyVersionModel.parseDate(json['lastAcceptedAt']),
    );
  }
}

class PendingPoliciesModel {
  final bool hasPending;
  final int pendingCount;
  final List<PolicyAcceptanceStatusModel> pendingPolicies;
  final List<String> userRoles;

  const PendingPoliciesModel({
    required this.hasPending,
    required this.pendingCount,
    required this.pendingPolicies,
    this.userRoles = const [],
  });

  const PendingPoliciesModel.empty()
    : hasPending = false,
      pendingCount = 0,
      pendingPolicies = const [],
      userRoles = const [];

  bool get isEmpty => pendingPolicies.isEmpty;
  bool get isNotEmpty => pendingPolicies.isNotEmpty;

  PolicyAcceptanceStatusModel? get firstPending =>
      pendingPolicies.isNotEmpty ? pendingPolicies.first : null;

  bool hasPendingType(String policyType) => pendingPolicies.any(
    (p) => p.policyType.toUpperCase() == policyType.toUpperCase(),
  );

  factory PendingPoliciesModel.fromJson(dynamic json) {
    if (json == null) {
      return const PendingPoliciesModel.empty();
    }
    if (json is List) {
      final list = json
          .whereType<Map>()
          .map(
            (item) => PolicyAcceptanceStatusModel.fromJson(
              Map<String, dynamic>.from(item),
            ),
          )
          .toList();
      return PendingPoliciesModel(
        hasPending: list.isNotEmpty,
        pendingCount: list.length,
        pendingPolicies: list,
      );
    }
    if (json is Map) {
      final map = Map<String, dynamic>.from(json);
      final rawList =
          map['pendingPolicies'] ?? map['policies'] ?? map['items'] ?? const [];
      final list = rawList is List
          ? rawList
                .whereType<Map>()
                .map(
                  (item) => PolicyAcceptanceStatusModel.fromJson(
                    Map<String, dynamic>.from(item),
                  ),
                )
                .toList()
          : <PolicyAcceptanceStatusModel>[];

      final rawRoles = map['userRoles'] ?? map['roles'] ?? const [];
      final roles = rawRoles is List
          ? rawRoles.map((r) => r.toString()).where((r) => r.isNotEmpty).toList()
          : <String>[];

      final parsedHasPending = map['hasPending'] is bool
          ? map['hasPending'] as bool
          : (map['requiresAcceptance'] is bool
                ? map['requiresAcceptance'] as bool
                : list.isNotEmpty);
      final parsedCount = map['pendingCount'] is num
          ? (map['pendingCount'] as num).toInt()
          : list.length;

      return PendingPoliciesModel(
        hasPending: parsedHasPending || list.isNotEmpty,
        pendingCount: parsedCount > 0 ? parsedCount : list.length,
        pendingPolicies: list,
        userRoles: roles,
      );
    }
    return const PendingPoliciesModel.empty();
  }
}
