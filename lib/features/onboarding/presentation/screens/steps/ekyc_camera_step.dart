import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../shared/widgets/sl_button.dart';
import '../../../../../shared/widgets/sl_text_field.dart';
import '../../../domain/seller_verification_model.dart';
import '../../onboarding_providers.dart';
import 'ekyc_capture_screen.dart';

class EkycCameraStep extends ConsumerStatefulWidget {
  const EkycCameraStep({
    super.key,
    this.isResubmit = false,
    this.verificationId,
  });

  final bool isResubmit;
  final String? verificationId;

  @override
  ConsumerState<EkycCameraStep> createState() => _EkycCameraStepState();
}

class _EkycCameraStepState extends ConsumerState<EkycCameraStep> {
  final _docNumberController = TextEditingController();
  File? _frontImage;
  File? _backImage;
  File? _selfieImage;
  bool _started = false;

  @override
  void dispose() {
    _docNumberController.dispose();
    super.dispose();
  }

  Future<void> _capture(EkycCaptureKind kind) async {
    final image = await Navigator.of(context).push<File>(
      MaterialPageRoute(builder: (_) => EkycCaptureScreen(kind: kind)),
    );
    if (!mounted || image == null) return;
    setState(() {
      switch (kind) {
        case EkycCaptureKind.idFront:
          _frontImage = image;
        case EkycCaptureKind.idBack:
          _backImage = image;
        case EkycCaptureKind.selfie:
          _selfieImage = image;
      }
    });
  }

  Future<void> _handleSubmit() async {
    final docNumber = _docNumberController.text.trim();
    final verification = ref.read(onboardingNotifierProvider).verification;
    final hasFront =
        _frontImage != null ||
        (widget.isResubmit &&
            verification?.documentFrontUrl.isNotEmpty == true);
    final hasBack =
        _backImage != null ||
        (widget.isResubmit && verification?.documentBackUrl.isNotEmpty == true);
    final hasSelfie =
        _selfieImage != null ||
        (widget.isResubmit && verification?.selfieUrl?.isNotEmpty == true);

    if (!widget.isResubmit &&
        (docNumber.length < 9 ||
            docNumber.length > 12 ||
            !RegExp(r'^\d+$').hasMatch(docNumber))) {
      _showError('Vui lòng nhập đúng số CMND (9 số) hoặc CCCD (12 số).');
      return;
    }
    if (!hasFront || !hasBack || !hasSelfie) {
      _showError('Vui lòng bổ sung đủ ảnh mặt trước, mặt sau và chân dung.');
      return;
    }
    final notifier = ref.read(onboardingNotifierProvider.notifier);
    final success = widget.isResubmit && widget.verificationId != null
        ? await notifier.resubmitEkyc(
            verificationId: widget.verificationId!,
            frontImage: _frontImage,
            backImage: _backImage,
            selfieImage: _selfieImage,
          )
        : await notifier.submitEkyc(
            documentNumber: docNumber,
            frontImage: _frontImage!,
            backImage: _backImage!,
            selfieImage: _selfieImage!,
          );

    if (!success && mounted) {
      final error = ref.read(onboardingNotifierProvider).errorMessage;
      _showError(error ?? 'Không thể gửi hồ sơ eKYC. Vui lòng thử lại.');
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: AppColors.error),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(onboardingNotifierProvider);
    if (!_started) return _buildIntro(state.verification);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            widget.isResubmit ? 'Cập nhật ảnh xác thực' : 'Xác thực danh tính',
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(
            'Chụp từng ảnh theo khung hướng dẫn. Bạn có thể thay ảnh cần cập nhật; ảnh cũ được giữ lại khi Backend cho phép.',
            style: TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 18),
          _EkycProgress(
            frontReady: _frontReady(state.verification),
            backReady: _backReady(state.verification),
            selfieReady: _selfieReady(state.verification),
          ),
          const SizedBox(height: 20),
          if (!widget.isResubmit) ...[
            SlTextField(
              label: 'Số Căn cước công dân (CCCD)',
              hint: 'Nhập số trên giấy tờ',
              controller: _docNumberController,
              keyboardType: TextInputType.number,
              prefixIcon: const Icon(
                Icons.badge_outlined,
                color: AppColors.textMuted,
              ),
            ),
            const SizedBox(height: 16),
          ],
          _buildPhotoCard(
            title: '1. CCCD mặt trước',
            subtitle: 'Rõ họ tên, số thẻ và ảnh chân dung trên thẻ.',
            localFile: _frontImage,
            existingUrl: widget.isResubmit
                ? state.verification?.documentFrontUrl
                : null,
            icon: Icons.credit_card_rounded,
            onTap: () => _capture(EkycCaptureKind.idFront),
          ),
          const SizedBox(height: 12),
          _buildPhotoCard(
            title: '2. CCCD mặt sau',
            subtitle: 'Rõ thông tin, mã QR và đủ bốn góc giấy tờ.',
            localFile: _backImage,
            existingUrl: widget.isResubmit
                ? state.verification?.documentBackUrl
                : null,
            icon: Icons.credit_card_outlined,
            onTap: () => _capture(EkycCaptureKind.idBack),
          ),
          const SizedBox(height: 12),
          _buildPhotoCard(
            title: '3. Ảnh chân dung',
            subtitle: 'Nhìn thẳng, đủ sáng và không che khuất khuôn mặt.',
            localFile: _selfieImage,
            existingUrl: widget.isResubmit
                ? state.verification?.selfieUrl
                : null,
            icon: Icons.face_rounded,
            onTap: () => _capture(EkycCaptureKind.selfie),
          ),
          const SizedBox(height: 22),
          if (state.isLoading) ...[
            const LinearProgressIndicator(),
            const SizedBox(height: 8),
            Text(
              state.progressMessage ?? 'Đang xử lý yêu cầu...',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 12),
          ],
          SlButton(
            text: widget.isResubmit
                ? 'Nộp lại hồ sơ'
                : 'Gửi yêu cầu xác thực',
            isLoading: state.isLoading,
            onPressed: state.isLoading ? null : _handleSubmit,
          ),
        ],
      ),
    );
  }

  Widget _buildIntro(SellerVerificationModel? verification) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 156,
            decoration: BoxDecoration(
              color: AppColors.primaryLight,
              borderRadius: BorderRadius.circular(24),
            ),
            child: const Icon(
              Icons.verified_user_outlined,
              size: 72,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 24),
          Text(
            'Xác thực danh tính',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 8),
          Text(
            'Thông tin giúp SecondLife xác minh người bán và bảo vệ giao dịch. Kết quả xác thực do hệ thống xử lý, ảnh chụp thành công không đồng nghĩa hồ sơ đã được duyệt.',
            style: TextStyle(color: AppColors.textSecondary, height: 1.5),
          ),
          const SizedBox(height: 22),
          const _PrepRow(
            icon: Icons.credit_card_outlined,
            text: 'Chuẩn bị CCCD còn rõ thông tin, đủ bốn góc và không bị lóa.',
          ),
          const SizedBox(height: 12),
          const _PrepRow(
            icon: Icons.face_retouching_natural,
            text:
                'Chụp chân dung trực diện, đủ sáng, không che khuất khuôn mặt.',
          ),
          const SizedBox(height: 12),
          const _PrepRow(
            icon: Icons.lock_outline_rounded,
            text:
                'Ảnh và dữ liệu định danh chỉ được gửi tới Backend để xử lý xác thực.',
          ),
          const SizedBox(height: 24),
          const _EkycProgress(
            frontReady: false,
            backReady: false,
            selfieReady: false,
          ),
          const SizedBox(height: 24),
          SlButton(
            text: 'Bắt đầu xác thực',
            onPressed: () => setState(() => _started = true),
          ),
        ],
      ),
    );
  }

  bool _frontReady(SellerVerificationModel? verification) =>
      _frontImage != null ||
      (widget.isResubmit && verification?.documentFrontUrl.isNotEmpty == true);
  bool _backReady(SellerVerificationModel? verification) =>
      _backImage != null ||
      (widget.isResubmit && verification?.documentBackUrl.isNotEmpty == true);
  bool _selfieReady(SellerVerificationModel? verification) =>
      _selfieImage != null ||
      (widget.isResubmit && verification?.selfieUrl?.isNotEmpty == true);

  Widget _buildPhotoCard({
    required String title,
    required String subtitle,
    required File? localFile,
    required String? existingUrl,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    final hasImage = localFile != null || (existingUrl?.isNotEmpty ?? false);
    Widget preview;
    if (localFile != null) {
      preview = Image.file(localFile, fit: BoxFit.cover);
    } else if (existingUrl?.isNotEmpty == true) {
      preview = Image.network(
        existingUrl!,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => Icon(icon, color: AppColors.primary),
      );
    } else {
      preview = Icon(icon, color: AppColors.primary, size: 28);
    }

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: hasImage ? AppColors.success : AppColors.border,
            width: hasImage ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Container(
                width: 76,
                height: 60,
                color: AppColors.primaryLight,
                child: preview,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    hasImage
                        ? (localFile == null
                              ? 'Ảnh hiện tại · Chạm để thay'
                              : 'Đã chọn · Chạm để chụp lại')
                        : 'Chạm để chụp hoặc chọn ảnh',
                    style: TextStyle(
                      fontSize: 11,
                      color: hasImage ? AppColors.success : AppColors.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              hasImage ? Icons.check_circle_rounded : Icons.camera_alt_outlined,
              color: hasImage ? AppColors.success : AppColors.textMuted,
            ),
          ],
        ),
      ),
    );
  }
}

class _EkycProgress extends StatelessWidget {
  const _EkycProgress({
    required this.frontReady,
    required this.backReady,
    required this.selfieReady,
  });

  final bool frontReady;
  final bool backReady;
  final bool selfieReady;

  @override
  Widget build(BuildContext context) {
    final labels = ['CCCD trước', 'CCCD sau', 'Chân dung'];
    final ready = [frontReady, backReady, selfieReady];
    return Row(
      children: List.generate(3, (index) {
        return Expanded(
          child: Row(
            children: [
              Expanded(
                child: Column(
                  children: [
                    CircleAvatar(
                      radius: 15,
                      backgroundColor: ready[index]
                          ? AppColors.success
                          : AppColors.primaryLight,
                      child: ready[index]
                          ? const Icon(
                              Icons.check,
                              color: Colors.white,
                              size: 17,
                            )
                          : Text(
                              '${index + 1}',
                              style: const TextStyle(
                                color: AppColors.primary,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      labels[index],
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 10,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (index < 2)
                Expanded(
                  child: Container(
                    height: 2,
                    margin: const EdgeInsets.only(bottom: 18),
                    color: AppColors.border,
                  ),
                ),
            ],
          ),
        );
      }),
    );
  }
}

class _PrepRow extends StatelessWidget {
  const _PrepRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 20, color: AppColors.primary),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary,
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }
}
