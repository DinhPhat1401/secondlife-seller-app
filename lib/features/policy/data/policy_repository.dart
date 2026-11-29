import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/network/error_handler.dart';
import '../../auth/presentation/auth_providers.dart';
import '../domain/policy_models.dart';

class _CachedPolicyEntry {
  final PolicyVersionModel policy;
  final DateTime cachedAt;

  const _CachedPolicyEntry(this.policy, this.cachedAt);
}

class PolicyRepository {
  final ApiClient client;
  final Map<String, _CachedPolicyEntry> _currentCache = {};
  final Map<String, PolicyVersionModel> _versionCache = {};

  PolicyRepository({required this.client});

  String _cacheKey(String type, String? audience, String language) =>
      '${type.toUpperCase()}|${(audience ?? '').toUpperCase()}|${language.toLowerCase()}';

  Future<PolicyVersionModel> getCurrentPolicy({
    String type = 'TERMS_OF_SERVICE',
    String? audience,
    String language = 'vi',
    bool forceRefresh = false,
  }) async {
    final key = _cacheKey(type, audience, language);
    final cached = _currentCache[key];
    if (!forceRefresh &&
        cached != null &&
        DateTime.now().difference(cached.cachedAt) <
            const Duration(minutes: 1)) {
      return cached.policy;
    }

    final queryParams = <String, dynamic>{
      'type': type,
      'language': language,
      if (audience != null && audience.trim().isNotEmpty)
        'audience': audience.trim(),
    };

    final response = await client.get<Map<String, dynamic>>(
      ApiEndpoints.policyCurrent,
      queryParameters: queryParams,
    );
    final data = response.data;
    if (data == null) {
      throw Exception('Không thể tải nội dung Điều khoản sử dụng hiện hành.');
    }
    final model = PolicyVersionModel.fromJson(data);
    _currentCache[key] = _CachedPolicyEntry(model, DateTime.now());
    if (model.id.isNotEmpty) {
      _versionCache[model.id] = model;
    }
    return model;
  }

  Future<PolicyVersionModel> getPolicyVersion(
    String versionId, {
    bool forceRefresh = false,
  }) async {
    if (!forceRefresh && _versionCache.containsKey(versionId)) {
      final cached = _versionCache[versionId]!;
      if (cached.contentMarkdown.isNotEmpty) {
        return cached;
      }
    }

    final response = await client.get<Map<String, dynamic>>(
      ApiEndpoints.policyVersionById(versionId),
    );
    final data = response.data;
    if (data == null) {
      throw Exception('Không thể tải chi tiết phiên bản điều khoản.');
    }
    final model = PolicyVersionModel.fromJson(data);
    if (model.id.isNotEmpty) {
      _versionCache[model.id] = model;
    }
    return model;
  }

  Future<List<PolicyVersionModel>> listPublishedVersions({
    String type = 'TERMS_OF_SERVICE',
    String? audience,
    String language = 'vi',
  }) async {
    final queryParams = <String, dynamic>{
      'type': type,
      'language': language,
      if (audience != null && audience.trim().isNotEmpty)
        'audience': audience.trim(),
    };

    final response = await client.get<dynamic>(
      ApiEndpoints.policyVersions,
      queryParameters: queryParams,
    );
    return _parsePolicyList(response.data);
  }

  Future<List<PolicyVersionModel>> getApplicablePolicies({
    String language = 'vi',
  }) async {
    final response = await client.get<dynamic>(
      ApiEndpoints.policyApplicable,
      queryParameters: {'language': language},
    );
    return _parsePolicyList(response.data);
  }

  Future<PolicyAcceptanceStatusModel> getAcceptanceStatus({
    String type = 'TERMS_OF_SERVICE',
    String? audience,
    String language = 'vi',
  }) async {
    final queryParams = <String, dynamic>{
      'type': type,
      'language': language,
      if (audience != null && audience.trim().isNotEmpty)
        'audience': audience.trim(),
    };

    final response = await client.get<Map<String, dynamic>>(
      ApiEndpoints.policyAcceptanceStatus,
      queryParameters: queryParams,
    );
    final data = response.data;
    if (data == null) {
      throw Exception('Không thể kiểm tra trạng thái chấp thuận chính sách.');
    }
    return PolicyAcceptanceStatusModel.fromJson(data);
  }

  Future<PendingPoliciesModel> getPendingPolicies({
    String language = 'vi',
  }) async {
    final response = await client.get<dynamic>(
      ApiEndpoints.policyAcceptancePending,
      queryParameters: {'language': language},
    );
    return PendingPoliciesModel.fromJson(response.data);
  }

  Future<PolicyAcceptanceStatusModel> acceptPolicy({
    required String policyVersionId,
    String source = 'MOBILE_SELLER',
    String context = 'POLICY_UPDATE',
    String locale = 'vi',
  }) async {
    final response = await client.post<Map<String, dynamic>>(
      ApiEndpoints.policyAcceptance,
      data: {
        'policyVersionId': policyVersionId,
        'accepted': true,
        'source': source,
        'context': context,
        'locale': locale,
      },
    );
    final data = response.data;
    if (data == null) {
      throw Exception('Không thể ghi nhận xác nhận chính sách.');
    }
    return PolicyAcceptanceStatusModel.fromJson(data);
  }

  void clearCache() {
    _currentCache.clear();
    _versionCache.clear();
  }

  List<PolicyVersionModel> _parsePolicyList(dynamic raw) {
    if (raw == null) return const [];
    final List<dynamic> items;
    if (raw is List) {
      items = raw;
    } else if (raw is Map) {
      final candidate = raw['items'] ?? raw['policies'] ?? raw['versions'];
      items = candidate is List ? candidate : const [];
    } else {
      items = const [];
    }
    return items
        .whereType<Map>()
        .map(
          (item) => PolicyVersionModel.fromJson(
            Map<String, dynamic>.from(item),
          ),
        )
        .toList();
  }
}

class PolicyConsentState {
  final bool isChecking;
  final bool isSubmitting;
  final bool hasChecked;
  final bool offlineBlocked;
  final List<PolicyAcceptanceStatusModel> pendingPolicies;
  final List<String> userRoles;
  final String? errorMessage;
  final DateTime? lastCheckedAt;

  const PolicyConsentState({
    this.isChecking = false,
    this.isSubmitting = false,
    this.hasChecked = false,
    this.offlineBlocked = false,
    this.pendingPolicies = const [],
    this.userRoles = const [],
    this.errorMessage,
    this.lastCheckedAt,
  });

  bool get hasPending => pendingPolicies.isNotEmpty;
  bool get requiresBlockingModal => pendingPolicies.isNotEmpty || offlineBlocked;
  PolicyAcceptanceStatusModel? get currentPending =>
      pendingPolicies.isNotEmpty ? pendingPolicies.first : null;

  PolicyConsentState copyWith({
    bool? isChecking,
    bool? isSubmitting,
    bool? hasChecked,
    bool? offlineBlocked,
    List<PolicyAcceptanceStatusModel>? pendingPolicies,
    List<String>? userRoles,
    String? errorMessage,
    bool clearError = false,
    DateTime? lastCheckedAt,
  }) {
    return PolicyConsentState(
      isChecking: isChecking ?? this.isChecking,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      hasChecked: hasChecked ?? this.hasChecked,
      offlineBlocked: offlineBlocked ?? this.offlineBlocked,
      pendingPolicies: pendingPolicies ?? this.pendingPolicies,
      userRoles: userRoles ?? this.userRoles,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      lastCheckedAt: lastCheckedAt ?? this.lastCheckedAt,
    );
  }
}

class PolicyConsentNotifier extends Notifier<PolicyConsentState> {
  @override
  PolicyConsentState build() => const PolicyConsentState();

  bool get offlineBlocked => state.offlineBlocked;

  Future<PendingPoliciesModel?> checkPendingConsent({
    bool force = false,
    String language = 'vi',
  }) async {
    if (state.isChecking && !force) return null;
    if (!ref.mounted) return null;

    state = state.copyWith(isChecking: true, clearError: true);
    try {
      final pending = await ref
          .read(policyRepositoryProvider)
          .getPendingPolicies(language: language);
      if (!ref.mounted) return null;
      state = state.copyWith(
        isChecking: false,
        hasChecked: true,
        offlineBlocked: false,
        pendingPolicies: pending.pendingPolicies,
        userRoles: pending.userRoles,
        clearError: true,
        lastCheckedAt: DateTime.now(),
      );
      return pending;
    } catch (e) {
      if (!ref.mounted) return null;
      if (e is AppException && e.statusCode == 401) {
        state = state.copyWith(
          isChecking: false,
          offlineBlocked: false,
          errorMessage: e.message,
        );
        return null;
      }
      // Mandatory policy status could not be verified (e.g. offline/network error).
      // Never bypass consent: mark offlineBlocked so blocking modal shows Retry/Logout.
      state = state.copyWith(
        isChecking: false,
        hasChecked: true,
        offlineBlocked: true,
        errorMessage: _formatError(e),
      );
      return null;
    }
  }

  Future<bool> acceptPendingPolicy({
    required String policyVersionId,
    String source = 'MOBILE_SELLER',
    String context = 'POLICY_UPDATE',
    String locale = 'vi',
  }) async {
    if (!ref.mounted) return false;
    state = state.copyWith(isSubmitting: true, clearError: true);
    try {
      await ref.read(policyRepositoryProvider).acceptPolicy(
        policyVersionId: policyVersionId,
        source: source,
        context: context,
        locale: locale,
      );
      if (!ref.mounted) return false;

      final remaining = state.pendingPolicies
          .where((p) => p.activePolicyVersionId != policyVersionId)
          .toList();
      state = state.copyWith(
        isSubmitting: false,
        pendingPolicies: remaining,
        offlineBlocked: false,
        clearError: true,
      );

      // Re-sync with backend so newly activated or remaining role policies are reflected.
      try {
        final refreshed = await ref
            .read(policyRepositoryProvider)
            .getPendingPolicies(language: locale);
        if (!ref.mounted) return true;
        state = state.copyWith(
          hasChecked: true,
          offlineBlocked: false,
          pendingPolicies: refreshed.pendingPolicies,
          userRoles: refreshed.userRoles,
          lastCheckedAt: DateTime.now(),
        );
      } catch (_) {
        // Keep optimistic remaining list if post-acceptance sync fails transiently.
      }
      return true;
    } catch (e) {
      if (!ref.mounted) return false;
      if (e is AppException && e.statusCode == 409) {
        state = state.copyWith(
          isSubmitting: false,
          errorMessage:
              'Phiên bản điều khoản vừa được cập nhật. Đang tải phiên bản mới nhất...',
        );
        await checkPendingConsent(force: true, language: locale);
        if (!ref.mounted) return false;
        state = state.copyWith(
          errorMessage:
              'Phiên bản điều khoản đã thay đổi. Vui lòng đọc và xác nhận lại phiên bản mới nhất.',
        );
        return false;
      }
      state = state.copyWith(
        isSubmitting: false,
        errorMessage: _formatError(e),
      );
      return false;
    }
  }

  void reset() {
    if (!ref.mounted) return;
    ref.read(policyRepositoryProvider).clearCache();
    state = const PolicyConsentState();
  }

  String _formatError(Object error) {
    if (error is AppException) return error.message;
    return error.toString().replaceFirst('Exception: ', '');
  }
}

final policyRepositoryProvider = Provider<PolicyRepository>((ref) {
  return PolicyRepository(client: ref.watch(apiClientProvider));
});

final policyConsentNotifierProvider =
    NotifierProvider<PolicyConsentNotifier, PolicyConsentState>(
      PolicyConsentNotifier.new,
    );

final currentTermsPolicyProvider = FutureProvider<PolicyVersionModel>((ref) {
  return ref.watch(policyRepositoryProvider).getCurrentPolicy();
});
