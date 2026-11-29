import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/theme/app_colors.dart';
import '../../auth/presentation/auth_providers.dart';
import '../data/policy_repository.dart';
import '../domain/policy_models.dart';

class TermsOfServiceScreen extends ConsumerStatefulWidget {
  final PolicyVersionModel? initialPolicy;
  final String? policyType;
  final String? audience;

  const TermsOfServiceScreen({
    super.key,
    this.initialPolicy,
    this.policyType,
    this.audience,
  });

  @override
  ConsumerState<TermsOfServiceScreen> createState() =>
      _TermsOfServiceScreenState();
}

class _TermsOfServiceScreenState extends ConsumerState<TermsOfServiceScreen> {
  PolicyVersionModel? _policy;
  List<PolicyVersionModel> _publishedVersions = const [];
  PolicyAcceptanceStatusModel? _acceptanceStatus;
  bool _loading = true;
  bool _loadingVersion = false;
  String? _error;
  bool _tocExpanded = false;
  final Map<String, GlobalKey> _sectionKeys = {};

  String get _effectivePolicyType =>
      widget.policyType ??
      _policy?.policyType ??
      widget.initialPolicy?.policyType ??
      'TERMS_OF_SERVICE';

  String? get _effectiveAudience =>
      widget.audience ?? _policy?.audience ?? widget.initialPolicy?.audience;

  @override
  void initState() {
    super.initState();
    if (widget.initialPolicy != null) {
      _policy = widget.initialPolicy;
      _loading = false;
      _loadSecondaryMetadata();
    } else {
      _loadPolicy();
    }
  }

  Future<void> _loadPolicy({bool forceRefresh = false}) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await ref
          .read(policyRepositoryProvider)
          .getCurrentPolicy(
            type: _effectivePolicyType,
            audience: widget.audience,
            forceRefresh: forceRefresh,
          );
      if (!mounted) return;
      setState(() {
        _policy = data;
        _loading = false;
      });
      await _loadSecondaryMetadata();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  Future<void> _loadSecondaryMetadata() async {
    final repo = ref.read(policyRepositoryProvider);
    final isAuthenticated = ref.read(authNotifierProvider).isAuthenticated;
    final policyType = _effectivePolicyType;
    final audience = _effectiveAudience;

    final versionsFuture = repo
        .listPublishedVersions(type: policyType, audience: audience)
        .catchError((_) => <PolicyVersionModel>[]);

    final statusFuture = isAuthenticated
        ? repo
              .getAcceptanceStatus(type: policyType, audience: audience)
              .then<PolicyAcceptanceStatusModel?>((v) => v)
              .catchError((_) => null)
        : Future<PolicyAcceptanceStatusModel?>.value(null);

    final results = await Future.wait<dynamic>([versionsFuture, statusFuture]);
    if (!mounted) return;

    final versions = results[0] as List<PolicyVersionModel>;
    final status = results[1] as PolicyAcceptanceStatusModel?;
    setState(() {
      _publishedVersions = versions;
      _acceptanceStatus = status;
    });
  }

  Future<void> _selectVersion(PolicyVersionModel target) async {
    if (_policy?.id == target.id || _loadingVersion) return;

    if (target.contentMarkdown.isNotEmpty) {
      setState(() {
        _policy = target;
        _sectionKeys.clear();
        _tocExpanded = false;
      });
      return;
    }

    setState(() => _loadingVersion = true);
    try {
      final full = await ref
          .read(policyRepositoryProvider)
          .getPolicyVersion(target.id);
      if (!mounted) return;
      setState(() {
        _policy = full;
        _sectionKeys.clear();
        _tocExpanded = false;
        _loadingVersion = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadingVersion = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Không thể tải phiên bản ${target.version}: ${e.toString().replaceFirst('Exception: ', '')}',
          ),
          backgroundColor: AppColors.error,
        ),
      );
    }
  }

  void _scrollToSection(String id) {
    setState(() => _tocExpanded = false);
    final key = _sectionKeys[id];
    final targetContext = key?.currentContext;
    if (targetContext != null) {
      Scrollable.ensureVisible(
        targetContext,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
        alignment: 0.05,
      );
    }
  }

  String _formatDate(DateTime? dt) {
    if (dt == null) return 'Chờ công bố ngày hiệu lực chính thức';
    return DateFormat('dd/MM/yyyy').format(dt);
  }

  String _formatDateTime(DateTime? dt) {
    if (dt == null) return '';
    return DateFormat('dd/MM/yyyy HH:mm').format(dt);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final surfaceColor = isDark ? colorScheme.surface : Colors.white;
    final borderColor = isDark
        ? colorScheme.outlineVariant
        : AppColors.border;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Điều khoản & Quy chế'),
        actions: [
          IconButton(
            tooltip: 'Tải lại',
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () => _loadPolicy(forceRefresh: true),
          ),
        ],
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null || _policy == null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.error_outline_rounded,
                            size: 48,
                            color: colorScheme.error,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            _error ??
                                'Không thể tải Điều khoản sử dụng hiện hành.',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodyMedium,
                          ),
                          const SizedBox(height: 16),
                          FilledButton.icon(
                            onPressed: () => _loadPolicy(forceRefresh: true),
                            icon: const Icon(Icons.refresh_rounded),
                            label: const Text('Thử lại'),
                          ),
                        ],
                      ),
                    ),
                  )
                : _buildContent(
                    context,
                    _policy!,
                    surfaceColor: surfaceColor,
                    borderColor: borderColor,
                    isDark: isDark,
                  ),
      ),
    );
  }

  Widget _buildContent(
    BuildContext context,
    PolicyVersionModel policy, {
    required Color surfaceColor,
    required Color borderColor,
    required bool isDark,
  }) {
    final theme = Theme.of(context);
    final parsed = parsePolicyMarkdown(policy.contentMarkdown);
    for (final item in parsed.toc) {
      _sectionKeys.putIfAbsent(item.id, () => GlobalKey());
    }

    final activeVersionInHistory = _publishedVersions
        .where((v) => v.isActive)
        .cast<PolicyVersionModel?>()
        .firstWhere((v) => v != null, orElse: () => null);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_loadingVersion)
            const Padding(
              padding: EdgeInsets.only(bottom: 10),
              child: LinearProgressIndicator(minHeight: 3),
            ),

          if (!policy.isActive && activeVersionInHistory != null) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.warningLight,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppColors.warning.withValues(alpha: 0.45),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.history_rounded,
                    size: 18,
                    color: AppColors.warning,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Bạn đang xem phiên bản lịch sử v${policy.version} (${policy.statusLabel}).',
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => _selectVersion(activeVersionInHistory),
                    child: const Text('Bản hiện hành'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],

          // Metadata Header Card
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: surfaceColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: borderColor),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.gavel_rounded,
                        color: AppColors.primary,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            policy.title,
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.primary,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  'Phiên bản ${policy.version}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.infoLight,
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  policy.audienceLabel,
                                  style: const TextStyle(
                                    color: AppColors.info,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              if (!policy.isActive)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 4,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.divider,
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    policy.statusLabel,
                                    style: const TextStyle(
                                      color: AppColors.textSecondary,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                if (_acceptanceStatus != null) ...[
                  const SizedBox(height: 12),
                  _buildAcceptanceBadge(context, _acceptanceStatus!),
                ],
                if (policy.changeSummary != null &&
                    policy.changeSummary!.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.primaryLight.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppColors.primary.withValues(alpha: 0.25),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.new_releases_outlined,
                          size: 16,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Tóm tắt thay đổi',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primary,
                                ),
                              ),
                              const SizedBox(height: 3),
                              Text(
                                policy.changeSummary!,
                                style: theme.textTheme.bodySmall?.copyWith(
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
                ],
                const SizedBox(height: 12),
                Divider(height: 1, color: borderColor),
                const SizedBox(height: 10),
                _MetaRow(
                  icon: Icons.schedule_rounded,
                  label: 'Ngày công bố:',
                  value: _formatDate(policy.publishedAt ?? policy.updatedAt),
                ),
                const SizedBox(height: 6),
                _MetaRow(
                  icon: Icons.event_available_rounded,
                  label: 'Ngày hiệu lực:',
                  value: _formatDate(policy.effectiveAt),
                ),
              ],
            ),
          ),

          // Version History Switcher (when multiple published versions exist)
          if (_publishedVersions.length > 1) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: surfaceColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: borderColor),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.history_edu_rounded,
                        size: 18,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Lịch sử phiên bản (${_publishedVersions.length})',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _publishedVersions.map((versionItem) {
                      final isSelected = versionItem.id == policy.id;
                      final label = versionItem.isActive
                          ? 'v${versionItem.version} (Hiện hành)'
                          : 'v${versionItem.version}';
                      return ChoiceChip(
                        label: Text(
                          label,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: isSelected
                                ? FontWeight.w700
                                : FontWeight.w500,
                          ),
                        ),
                        selected: isSelected,
                        onSelected: _loadingVersion
                            ? null
                            : (_) => _selectVersion(versionItem),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),
          ],

          // Collapsible Table of Contents
          if (parsed.toc.isNotEmpty) ...[
            const SizedBox(height: 14),
            Container(
              decoration: BoxDecoration(
                color: surfaceColor,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: borderColor),
              ),
              child: Column(
                children: [
                  InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => setState(() => _tocExpanded = !_tocExpanded),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.toc_rounded,
                            size: 20,
                            color: AppColors.primary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Mục lục (${parsed.toc.length} điều khoản)',
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Icon(
                            _tocExpanded
                                ? Icons.keyboard_arrow_up_rounded
                                : Icons.keyboard_arrow_down_rounded,
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_tocExpanded) ...[
                    Divider(height: 1, color: borderColor),
                    for (final item in parsed.toc)
                      InkWell(
                        onTap: () => _scrollToSection(item.id),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 10,
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.chevron_right_rounded,
                                size: 16,
                                color: AppColors.primary,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  item.title,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ],

          // Document Body
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: surfaceColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: borderColor),
            ),
            child: PolicyMarkdownContent(
              markdown: policy.contentMarkdown,
              sectionKeys: _sectionKeys,
              borderColor: borderColor,
              isDark: isDark,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAcceptanceBadge(
    BuildContext context,
    PolicyAcceptanceStatusModel status,
  ) {
    if (status.acceptedCurrentVersion) {
      final timeText = _formatDateTime(
        status.acceptedAt ?? status.lastConfirmedAt ?? status.lastAcceptedAt,
      );
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: AppColors.successLight,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: AppColors.success.withValues(alpha: 0.35),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(
              Icons.verified_rounded,
              size: 18,
              color: AppColors.success,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                timeText.isNotEmpty
                    ? 'Bạn đã đồng ý phiên bản ${status.activeVersion} vào lúc $timeText'
                    : 'Bạn đã đồng ý phiên bản ${status.activeVersion}',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (status.lastAcceptedVersion != null &&
        status.lastAcceptedVersion!.isNotEmpty) {
      final prevTime = _formatDateTime(status.lastAcceptedAt);
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: AppColors.warningLight,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: AppColors.warning.withValues(alpha: 0.45),
          ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(
              Icons.pending_actions_rounded,
              size: 18,
              color: AppColors.warning,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                prevTime.isNotEmpty
                    ? 'Đã đồng ý trước đó: v${status.lastAcceptedVersion} ($prevTime). Chưa xác nhận bản hiện hành v${status.activeVersion}.'
                    : 'Đã đồng ý trước đó: v${status.lastAcceptedVersion}. Chưa xác nhận bản hiện hành v${status.activeVersion}.',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: AppColors.infoLight,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.info.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.info_outline_rounded,
            size: 18,
            color: AppColors.info,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Bạn chưa xác nhận đồng ý phiên bản hiện hành v${status.activeVersion}.',
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class PolicyMarkdownContent extends StatelessWidget {
  final String markdown;
  final Map<String, GlobalKey>? sectionKeys;
  final Color borderColor;
  final bool isDark;

  const PolicyMarkdownContent({
    super.key,
    required this.markdown,
    this.sectionKeys,
    this.borderColor = AppColors.border,
    this.isDark = false,
  });

  @override
  Widget build(BuildContext context) {
    final parsed = parsePolicyMarkdown(markdown);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: parsed.blocks
          .map((b) => _buildBlock(context, b, borderColor, isDark))
          .toList(),
    );
  }

  Widget _buildBlock(
    BuildContext context,
    PolicyMdBlock block,
    Color borderColor,
    bool isDark,
  ) {
    final theme = Theme.of(context);
    final textColor = theme.textTheme.bodyMedium?.color ?? AppColors.textPrimary;

    switch (block.type) {
      case PolicyMdType.h1:
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text(
            block.text,
            style: theme.textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w800,
            ),
          ),
        );
      case PolicyMdType.h2:
        return Container(
          key: sectionKeys?[block.id],
          margin: const EdgeInsets.only(top: 18, bottom: 8),
          padding: const EdgeInsets.only(bottom: 6),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: AppColors.primary.withValues(alpha: 0.3),
              ),
            ),
          ),
          child: Text(
            block.text,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
              color: isDark ? Colors.white : AppColors.textPrimary,
            ),
          ),
        );
      case PolicyMdType.h3:
        return Padding(
          padding: const EdgeInsets.only(top: 12, bottom: 6),
          child: Text(
            block.text,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        );
      case PolicyMdType.hr:
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Divider(height: 1, color: borderColor),
        );
      case PolicyMdType.paragraph:
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: _InlineFormattedText(text: block.text, baseColor: textColor),
        );
      case PolicyMdType.ul:
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: block.items
                .map(
                  (item) => Padding(
                    padding: const EdgeInsets.only(bottom: 5),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '•  ',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: textColor,
                          ),
                        ),
                        Expanded(
                          child: _InlineFormattedText(
                            text: item,
                            baseColor: textColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
                .toList(),
          ),
        );
      case PolicyMdType.ol:
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < block.items.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 5),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 24,
                        child: Text(
                          '${i + 1}.',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: textColor,
                          ),
                        ),
                      ),
                      Expanded(
                        child: _InlineFormattedText(
                          text: block.items[i],
                          baseColor: textColor,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        );
      case PolicyMdType.table:
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Table(
                defaultColumnWidth: const IntrinsicColumnWidth(),
                border: TableBorder.all(color: borderColor, width: 1),
                children: [
                  TableRow(
                    decoration: BoxDecoration(
                      color: isDark
                          ? AppColors.primary.withValues(alpha: 0.28)
                          : const Color(0xFF24263E),
                    ),
                    children: block.headers
                        .map(
                          (h) => Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 9,
                            ),
                            child: Text(
                              h,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                  for (var r = 0; r < block.rows.length; r++)
                    TableRow(
                      decoration: BoxDecoration(
                        color: r.isOdd
                            ? (isDark
                                  ? Colors.white.withValues(alpha: 0.04)
                                  : const Color(0xFFFAF8F5))
                            : Colors.transparent,
                      ),
                      children: [
                        for (var c = 0; c < block.headers.length; c++)
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            child: _InlineFormattedText(
                              text: c < block.rows[r].length
                                  ? block.rows[r][c]
                                  : '',
                              baseColor: textColor,
                              fontSize: 12,
                            ),
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        );
    }
  }
}

class _MetaRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;

  const _MetaRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.bodySmall;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 15, color: AppColors.primary),
        const SizedBox(width: 6),
        Expanded(
          child: Text.rich(
            TextSpan(
              style: style,
              children: [
                TextSpan(
                  text: '$label ',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                TextSpan(text: value),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _InlineFormattedText extends StatelessWidget {
  final String text;
  final Color baseColor;
  final double fontSize;

  const _InlineFormattedText({
    required this.text,
    required this.baseColor,
    this.fontSize = 13.5,
  });

  @override
  Widget build(BuildContext context) {
    final regex = RegExp(r'(\*\*[^*]+\*\*|`[^`]+`|\*[^*]+\*)');
    final spans = <InlineSpan>[];
    var start = 0;
    for (final match in regex.allMatches(text)) {
      if (match.start > start) {
        spans.add(TextSpan(text: text.substring(start, match.start)));
      }
      final token = match.group(0)!;
      if (token.startsWith('**') && token.endsWith('**')) {
        spans.add(
          TextSpan(
            text: token.substring(2, token.length - 2),
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        );
      } else if (token.startsWith('`') && token.endsWith('`')) {
        spans.add(
          TextSpan(
            text: token.substring(1, token.length - 1),
            style: TextStyle(
              fontFamily: 'monospace',
              fontWeight: FontWeight.w600,
              fontSize: fontSize - 0.5,
            ),
          ),
        );
      } else if (token.startsWith('*') && token.endsWith('*')) {
        spans.add(
          TextSpan(
            text: token.substring(1, token.length - 1),
            style: const TextStyle(fontStyle: FontStyle.italic),
          ),
        );
      }
      start = match.end;
    }
    if (start < text.length) {
      spans.add(TextSpan(text: text.substring(start)));
    }
    return Text.rich(
      TextSpan(
        style: TextStyle(fontSize: fontSize, height: 1.5, color: baseColor),
        children: spans,
      ),
    );
  }
}

class PolicyConsentCheckbox extends StatefulWidget {
  final bool value;
  final ValueChanged<bool> onChanged;
  final VoidCallback onOpenPolicy;
  final String prefixText;
  final String linkText;
  final String suffixText;
  final String? errorText;

  const PolicyConsentCheckbox({
    super.key,
    required this.value,
    required this.onChanged,
    required this.onOpenPolicy,
    required this.prefixText,
    required this.linkText,
    required this.suffixText,
    this.errorText,
  });

  @override
  State<PolicyConsentCheckbox> createState() => _PolicyConsentCheckboxState();
}

class _PolicyConsentCheckboxState extends State<PolicyConsentCheckbox> {
  late final TapGestureRecognizer _linkRecognizer;

  @override
  void initState() {
    super.initState();
    _linkRecognizer = TapGestureRecognizer()..onTap = widget.onOpenPolicy;
  }

  @override
  void dispose() {
    _linkRecognizer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final textColor =
        theme.textTheme.bodyMedium?.color ?? AppColors.textPrimary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 24,
              height: 24,
              child: Checkbox(
                value: widget.value,
                activeColor: AppColors.primary,
                onChanged: (v) => widget.onChanged(v ?? false),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text.rich(
                TextSpan(
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.4,
                    color: textColor,
                  ),
                  children: [
                    TextSpan(text: widget.prefixText),
                    TextSpan(
                      text: widget.linkText,
                      recognizer: _linkRecognizer,
                      style: const TextStyle(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w700,
                        decoration: TextDecoration.underline,
                        decorationColor: AppColors.primary,
                      ),
                    ),
                    TextSpan(text: widget.suffixText),
                  ],
                ),
              ),
            ),
          ],
        ),
        if (widget.errorText != null && widget.errorText!.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(left: 34, top: 6),
            child: Text(
              widget.errorText!,
              style: TextStyle(
                color: theme.colorScheme.error,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
      ],
    );
  }
}

enum PolicyMdType { h1, h2, h3, hr, paragraph, ul, ol, table }

class PolicyMdBlock {
  final PolicyMdType type;
  final String id;
  final String text;
  final List<String> items;
  final List<String> headers;
  final List<List<String>> rows;

  const PolicyMdBlock({
    required this.type,
    this.id = '',
    this.text = '',
    this.items = const [],
    this.headers = const [],
    this.rows = const [],
  });
}

class PolicyTocEntry {
  final String id;
  final String title;
  const PolicyTocEntry(this.id, this.title);
}

class ParsedPolicyMd {
  final List<PolicyMdBlock> blocks;
  final List<PolicyTocEntry> toc;
  const ParsedPolicyMd(this.blocks, this.toc);
}

List<String> _splitTableRow(String line) {
  var trimmed = line.trim();
  if (trimmed.startsWith('|')) trimmed = trimmed.substring(1);
  if (trimmed.endsWith('|')) trimmed = trimmed.substring(0, trimmed.length - 1);
  return trimmed.split('|').map((c) => c.trim()).toList();
}

bool _isTableSep(String line) {
  final t = line.trim();
  if (!t.contains('|')) return false;
  final cells = _splitTableRow(t);
  return cells.isNotEmpty &&
      cells.every((c) => RegExp(r'^:?-{3,}:?$').hasMatch(c));
}

ParsedPolicyMd parsePolicyMarkdown(String markdown) {
  final lines = markdown.replaceAll('\r\n', '\n').split('\n');
  final blocks = <PolicyMdBlock>[];
  final toc = <PolicyTocEntry>[];
  var headingCount = 0;
  var i = 0;

  while (i < lines.length) {
    final line = lines[i].trim();
    if (line.isEmpty) {
      i++;
      continue;
    }
    if (RegExp(r'^-{3,}$').hasMatch(line) ||
        RegExp(r'^\*{3,}$').hasMatch(line)) {
      blocks.add(const PolicyMdBlock(type: PolicyMdType.hr));
      i++;
      continue;
    }
    final hMatch = RegExp(r'^(#{1,3})\s+(.+)$').firstMatch(line);
    if (hMatch != null) {
      final level = hMatch.group(1)!.length;
      final text = hMatch.group(2)!.trim();
      headingCount++;
      final id = 'sec_$headingCount';
      final type = level == 1
          ? PolicyMdType.h1
          : level == 2
              ? PolicyMdType.h2
              : PolicyMdType.h3;
      blocks.add(PolicyMdBlock(type: type, id: id, text: text));
      if (type == PolicyMdType.h2) {
        toc.add(PolicyTocEntry(id, text));
      }
      i++;
      continue;
    }
    if (line.contains('|') &&
        i + 1 < lines.length &&
        _isTableSep(lines[i + 1])) {
      final headers = _splitTableRow(line);
      i += 2;
      final rows = <List<String>>[];
      while (i < lines.length && lines[i].trim().contains('|')) {
        rows.add(_splitTableRow(lines[i]));
        i++;
      }
      blocks.add(
        PolicyMdBlock(type: PolicyMdType.table, headers: headers, rows: rows),
      );
      continue;
    }
    if (RegExp(r'^[-*•]\s+').hasMatch(line)) {
      final items = <String>[];
      while (i < lines.length &&
          RegExp(r'^\s*[-*•]\s+').hasMatch(lines[i])) {
        items.add(lines[i].trim().replaceFirst(RegExp(r'^[-*•]\s+'), ''));
        i++;
      }
      blocks.add(PolicyMdBlock(type: PolicyMdType.ul, items: items));
      continue;
    }
    if (RegExp(r'^\d+\.\s+').hasMatch(line)) {
      final items = <String>[];
      while (i < lines.length &&
          RegExp(r'^\s*\d+\.\s+').hasMatch(lines[i])) {
        items.add(lines[i].trim().replaceFirst(RegExp(r'^\d+\.\s+'), ''));
        i++;
      }
      blocks.add(PolicyMdBlock(type: PolicyMdType.ol, items: items));
      continue;
    }
    final para = <String>[line];
    i++;
    while (i < lines.length) {
      final next = lines[i].trim();
      if (next.isEmpty ||
          RegExp(r'^#{1,3}\s+').hasMatch(next) ||
          RegExp(r'^-{3,}$').hasMatch(next) ||
          RegExp(r'^[-*•]\s+').hasMatch(next) ||
          RegExp(r'^\d+\.\s+').hasMatch(next) ||
          (next.contains('|') &&
              i + 1 < lines.length &&
              _isTableSep(lines[i + 1]))) {
        break;
      }
      para.add(next);
      i++;
    }
    blocks.add(
      PolicyMdBlock(type: PolicyMdType.paragraph, text: para.join(' ')),
    );
  }

  return ParsedPolicyMd(blocks, toc);
}
