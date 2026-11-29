import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/error_handler.dart';
import '../../../core/theme/app_colors.dart';
import '../../auth/presentation/auth_providers.dart';
import '../data/policy_repository.dart';
import '../domain/policy_models.dart';
import 'terms_of_service_screen.dart';

class PolicyReacceptanceDialog extends ConsumerStatefulWidget {
  final Future<void> Function()? onLogout;
  final VoidCallback? onAllAccepted;
  final String source;
  final String contextTag;

  const PolicyReacceptanceDialog({
    super.key,
    this.onLogout,
    this.onAllAccepted,
    this.source = 'MOBILE_SELLER',
    this.contextTag = 'POLICY_UPDATE',
  });

  static Future<bool?> show(
    BuildContext context, {
    Future<void> Function()? onLogout,
    VoidCallback? onAllAccepted,
    String source = 'MOBILE_SELLER',
    String contextTag = 'POLICY_UPDATE',
  }) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      useRootNavigator: true,
      builder: (_) => PolicyReacceptanceDialog(
        onLogout: onLogout,
        onAllAccepted: onAllAccepted,
        source: source,
        contextTag: contextTag,
      ),
    );
  }

  @override
  ConsumerState<PolicyReacceptanceDialog> createState() =>
      _PolicyReacceptanceDialogState();
}

class _PolicyReacceptanceDialogState
    extends ConsumerState<PolicyReacceptanceDialog> {
  final ScrollController _scrollController = ScrollController();
  final Map<String, PolicyVersionModel> _fetchedDocuments = {};

  bool _accepted = false; // Never auto-checked; always false by default.
  bool _loggingOut = false;
  bool _hasPopped = false;
  int _completedCount = 0;
  int _totalSteps = 0;

  String? _loadingVersionId;
  String? _activeLoadedVersionId;
  PolicyVersionModel? _loadedPolicy;
  String? _documentError;

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  void _ensureDocumentLoaded(PolicyAcceptanceStatusModel pending) {
    final targetId = pending.activePolicyVersionId;
    if (targetId.isEmpty) {
      if (_documentError == null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted) return;
          setState(() {
            _activeLoadedVersionId = targetId;
            _loadedPolicy = null;
            _documentError =
                'Không xác định được mã phiên bản điều khoản cần đồng ý.';
          });
        });
      }
      return;
    }

    if (_activeLoadedVersionId == targetId || _loadingVersionId == targetId) {
      return;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _loadPolicyDocument(pending);
    });
  }

  Future<void> _loadPolicyDocument(
    PolicyAcceptanceStatusModel pending, {
    bool forceRefresh = false,
  }) async {
    final versionId = pending.activePolicyVersionId;
    if (!forceRefresh && _fetchedDocuments.containsKey(versionId)) {
      setState(() {
        _accepted = false;
        _loadingVersionId = null;
        _activeLoadedVersionId = versionId;
        _loadedPolicy = _fetchedDocuments[versionId];
        _documentError = null;
      });
      _resetScroll();
      return;
    }

    setState(() {
      _accepted = false;
      _loadingVersionId = versionId;
      _activeLoadedVersionId = null;
      _loadedPolicy = null;
      _documentError = null;
    });

    try {
      final doc = await ref
          .read(policyRepositoryProvider)
          .getPolicyVersion(versionId, forceRefresh: forceRefresh);
      if (!mounted) return;
      _fetchedDocuments[versionId] = doc;
      setState(() {
        _loadingVersionId = null;
        _activeLoadedVersionId = versionId;
        _loadedPolicy = doc;
        _documentError = null;
      });
      _resetScroll();
    } catch (e) {
      if (!mounted) return;
      final message = e is AppException
          ? e.message
          : e.toString().replaceFirst('Exception: ', '');
      setState(() {
        _loadingVersionId = null;
        _activeLoadedVersionId = versionId;
        _loadedPolicy = null;
        _documentError = message;
      });
    }
  }

  void _resetScroll() {
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
  }

  void _closeIfComplete(PolicyConsentState state) {
    if (_hasPopped) return;
    if (!state.offlineBlocked &&
        state.pendingPolicies.isEmpty &&
        state.hasChecked &&
        !state.isChecking &&
        !state.isSubmitting) {
      _hasPopped = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        widget.onAllAccepted?.call();
        if (Navigator.of(context).canPop()) {
          Navigator.of(context).pop(true);
        }
      });
    }
  }

  Future<void> _handleConfirm(PolicyAcceptanceStatusModel pending) async {
    if (!_accepted || _loadedPolicy == null) return;
    final ok = await ref
        .read(policyConsentNotifierProvider.notifier)
        .acceptPendingPolicy(
          policyVersionId: pending.activePolicyVersionId,
          source: widget.source,
          context: widget.contextTag,
        );
    if (!mounted) return;

    if (ok) {
      setState(() {
        _completedCount += 1;
        _accepted = false;
      });
      final latest = ref.read(policyConsentNotifierProvider);
      _closeIfComplete(latest);
    } else {
      // On 409 Conflict or error, always require explicit re-confirmation.
      setState(() {
        _accepted = false;
        _activeLoadedVersionId = null;
      });
    }
  }

  Future<void> _handleRetryCheck() async {
    await ref
        .read(policyConsentNotifierProvider.notifier)
        .checkPendingConsent(force: true);
    if (!mounted) return;
    final latest = ref.read(policyConsentNotifierProvider);
    _closeIfComplete(latest);
  }

  Future<void> _handleLogout() async {
    if (_loggingOut) return;
    setState(() => _loggingOut = true);
    try {
      if (widget.onLogout != null) {
        await widget.onLogout!();
      } else {
        await ref.read(authNotifierProvider.notifier).logout();
      }
      if (!mounted) return;
      _hasPopped = true;
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop(false);
      }
    } finally {
      if (mounted) {
        setState(() => _loggingOut = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final consentState = ref.watch(policyConsentNotifierProvider);
    final currentPending = consentState.currentPending;

    if (currentPending != null) {
      final expectedTotal = _completedCount + consentState.pendingPolicies.length;
      if (expectedTotal > _totalSteps) {
        _totalSteps = expectedTotal;
      }
      _ensureDocumentLoaded(currentPending);
    } else {
      _closeIfComplete(consentState);
    }

    final screenSize = MediaQuery.sizeOf(context);
    final maxDialogHeight = (screenSize.height * 0.88).clamp(320.0, 720.0);

    return PopScope(
      canPop: false,
      child: Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 520,
            maxHeight: maxDialogHeight,
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: currentPending == null
                ? _buildOfflineOrCheckingView(context, consentState)
                : _buildPolicyConsentView(
                    context,
                    consentState,
                    currentPending,
                  ),
          ),
        ),
      ),
    );
  }

  Widget _buildOfflineOrCheckingView(
    BuildContext context,
    PolicyConsentState consentState,
  ) {
    final theme = Theme.of(context);
    if (consentState.isChecking && !consentState.offlineBlocked) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 14),
            Text(
              'Đang kiểm tra điều khoản bắt buộc...',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
      );
    }

    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.errorLight,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.wifi_off_rounded,
                size: 32,
                color: AppColors.error,
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'Không thể xác minh điều khoản bắt buộc',
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            consentState.errorMessage ??
                'Không thể kết nối máy chủ để tải điều khoản bắt buộc hiện hành. Vui lòng kiểm tra kết nối mạng và thử lại hoặc đăng xuất.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodySmall?.copyWith(
              color: AppColors.textSecondary,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: consentState.isChecking || _loggingOut
                ? null
                : _handleRetryCheck,
            icon: consentState.isChecking
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.refresh_rounded, size: 18),
            label: const Text('Thử lại'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: _loggingOut ? null : _handleLogout,
            icon: const Icon(Icons.logout_rounded, size: 18),
            label: Text(_loggingOut ? 'Đang đăng xuất...' : 'Đăng xuất'),
          ),
        ],
      ),
    );
  }

  Widget _buildPolicyConsentView(
    BuildContext context,
    PolicyConsentState consentState,
    PolicyAcceptanceStatusModel pending,
  ) {
    final theme = Theme.of(context);
    final isLoadingDoc = _loadingVersionId == pending.activePolicyVersionId;
    final displayTitle = _loadedPolicy?.title.isNotEmpty == true
        ? _loadedPolicy!.title
        : (pending.activeTitle.isNotEmpty
              ? pending.activeTitle
              : pending.policyTypeLabel);
    final displayVersion = _loadedPolicy?.version.isNotEmpty == true
        ? _loadedPolicy!.version
        : pending.activeVersion;
    final changeSummary =
        _loadedPolicy?.changeSummary ?? pending.changeSummary;

    final currentStepNumber = (_completedCount + 1).clamp(
      1,
      _totalSteps > 0 ? _totalSteps : 1,
    );
    final showStepProgress = _totalSteps > 1;
    final hasNextPolicy = consentState.pendingPolicies.length > 1;

    final canToggleCheckbox =
        !isLoadingDoc &&
        _loadedPolicy != null &&
        _documentError == null &&
        !consentState.isSubmitting &&
        !_loggingOut;

    final canConfirm = canToggleCheckbox && _accepted;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Header
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: AppColors.primaryLight,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.gavel_rounded,
                color: AppColors.primary,
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Cập nhật điều khoản bắt buộc',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    displayTitle,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            if (showStepProgress) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '$currentStepNumber / $_totalSteps',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 10),

        // Metadata badges
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            _BadgeChip(
              icon: Icons.verified_outlined,
              label: 'Phiên bản $displayVersion',
              backgroundColor: AppColors.primaryLight,
              foregroundColor: AppColors.primary,
            ),
            _BadgeChip(
              icon: Icons.people_outline_rounded,
              label: pending.audienceLabel,
              backgroundColor: AppColors.infoLight,
              foregroundColor: AppColors.info,
            ),
            _BadgeChip(
              icon: Icons.description_outlined,
              label: pending.policyTypeLabel,
              backgroundColor: AppColors.divider,
              foregroundColor: AppColors.textPrimary,
            ),
          ],
        ),
        const SizedBox(height: 10),

        // Scrollable Policy Document Area
        Flexible(
          child: Container(
            width: double.infinity,
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            child: isLoadingDoc
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CircularProgressIndicator(),
                          SizedBox(height: 12),
                          Text(
                            'Đang tải nội dung điều khoản...',
                            style: TextStyle(
                              fontSize: 12.5,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                : _documentError != null
                    ? Center(
                        child: SingleChildScrollView(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.cloud_off_rounded,
                                size: 32,
                                color: AppColors.error,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                _documentError!,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: AppColors.textPrimary,
                                  height: 1.4,
                                ),
                              ),
                              const SizedBox(height: 12),
                              OutlinedButton.icon(
                                onPressed: () => _loadPolicyDocument(
                                  pending,
                                  forceRefresh: true,
                                ),
                                icon: const Icon(
                                  Icons.refresh_rounded,
                                  size: 16,
                                ),
                                label: const Text('Thử lại'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : Scrollbar(
                        controller: _scrollController,
                        thumbVisibility: true,
                        child: SingleChildScrollView(
                          controller: _scrollController,
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (changeSummary != null &&
                                  changeSummary.isNotEmpty) ...[
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: AppColors.warningLight,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: AppColors.warning.withValues(
                                        alpha: 0.45,
                                      ),
                                    ),
                                  ),
                                  child: Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Icon(
                                        Icons.info_outline_rounded,
                                        size: 16,
                                        color: AppColors.warning,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            const Text(
                                              'Tóm tắt thay đổi',
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w700,
                                                color: AppColors.textPrimary,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              changeSummary,
                                              style: const TextStyle(
                                                fontSize: 12,
                                                color: AppColors.textPrimary,
                                                height: 1.4,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 10),
                              ],
                              PolicyMarkdownContent(
                                markdown:
                                    _loadedPolicy?.contentMarkdown ?? '',
                                borderColor: AppColors.border,
                                isDark: false,
                              ),
                            ],
                          ),
                        ),
                      ),
          ),
        ),

        // Error Banner (e.g. 409 Conflict or Submit failure)
        if (consentState.errorMessage != null &&
            consentState.errorMessage!.isNotEmpty) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.errorLight,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: AppColors.error.withValues(alpha: 0.4),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.error_outline_rounded,
                  size: 16,
                  color: AppColors.error,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    consentState.errorMessage!,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.error,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],

        const SizedBox(height: 10),

        // Explicit Unchecked Consent Checkbox
        InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: canToggleCheckbox
              ? () => setState(() => _accepted = !_accepted)
              : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 24,
                  height: 24,
                  child: Checkbox(
                    value: _accepted,
                    activeColor: AppColors.primary,
                    onChanged: canToggleCheckbox
                        ? (v) => setState(() => _accepted = v ?? false)
                        : null,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Tôi xác nhận đã đọc, hiểu và đồng ý với $displayTitle (Phiên bản $displayVersion).',
                    style: const TextStyle(
                      fontSize: 12.5,
                      height: 1.4,
                      color: AppColors.textPrimary,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 12),

        // Stacked action buttons for zero horizontal overflow on 360px screens
        FilledButton(
          onPressed: canConfirm ? () => _handleConfirm(pending) : null,
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.primary,
            minimumSize: const Size.fromHeight(44),
          ),
          child: consentState.isSubmitting
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : Text(
                  hasNextPolicy ? 'Đồng ý và tiếp tục' : 'Xác nhận đồng ý',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          onPressed: consentState.isSubmitting || _loggingOut
              ? null
              : _handleLogout,
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(40),
          ),
          icon: const Icon(Icons.logout_rounded, size: 17),
          label: Text(_loggingOut ? 'Đang đăng xuất...' : 'Đăng xuất'),
        ),
      ],
    );
  }
}

class _BadgeChip extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color backgroundColor;
  final Color foregroundColor;

  const _BadgeChip({
    required this.icon,
    required this.label,
    required this.backgroundColor,
    required this.foregroundColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: foregroundColor),
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: foregroundColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
