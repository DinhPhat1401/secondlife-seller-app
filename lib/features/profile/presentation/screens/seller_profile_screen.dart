import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/auth_providers.dart';
import '../../../wallet/presentation/widgets/saved_bank_accounts_sheet.dart';
import '../profile_providers.dart';
import '../widgets/change_password_sheet.dart';
import '../widgets/edit_profile_sheet.dart';

class SellerProfileScreen extends ConsumerWidget {
  const SellerProfileScreen({super.key});

  Future<void> _pickAndUploadAvatar(BuildContext context, WidgetRef ref) async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
      maxWidth: 1024,
    );
    if (picked == null || !context.mounted) return;
    final ok = await ref
        .read(profileNotifierProvider.notifier)
        .uploadAndSaveAvatar(File(picked.path));
    if (!context.mounted) return;
    final latest = ref.read(profileNotifierProvider);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? (latest.successMessage ?? 'Đã cập nhật ảnh đại diện thành công!')
              : (latest.errorMessage ?? 'Không thể tải ảnh đại diện lên.'),
        ),
        backgroundColor: ok ? AppColors.success : AppColors.error,
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(profileNotifierProvider);
    final profile = state.profile;
    final pickupAddress = state.pickupAddress;
    final displayPickupAddress = pickupAddress?.address.trim().isNotEmpty == true
        ? pickupAddress!.address
        : profile?.fullAddress ?? 'Chưa thiết lập địa chỉ kho';
    final dateFormatter = DateFormat('dd/MM/yyyy');

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Hồ Sơ & Cài Đặt Shop', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        actions: [
          IconButton(
            tooltip: 'Làm mới',
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.read(profileNotifierProvider.notifier).loadProfile(),
          ),
        ],
      ),
      body: state.isLoading && profile == null
          ? const Center(child: CircularProgressIndicator())
          : profile == null
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Text('Không tìm thấy thông tin hồ sơ'),
                      const SizedBox(height: 12),
                      ElevatedButton(
                        onPressed: () => ref.read(profileNotifierProvider.notifier).loadProfile(),
                        child: const Text('Thử lại'),
                      ),
                    ],
                  ),
                )
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Header Card: Avatar & Name
                      Container(
                        padding: const EdgeInsets.all(20),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: AppColors.border),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.02),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Column(
                          children: [
                            InkWell(
                              borderRadius: BorderRadius.circular(48),
                              onTap: state.isSaving
                                  ? null
                                  : () => _pickAndUploadAvatar(context, ref),
                              child: Stack(
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(44),
                                    child: Container(
                                      width: 88,
                                      height: 88,
                                      color: AppColors.primaryLight,
                                      child: profile.avatarUrl.isNotEmpty
                                          ? Image.network(
                                              profile.avatarUrl,
                                              fit: BoxFit.cover,
                                              errorBuilder: (_, _, _) => Center(
                                                child: Text(
                                                  profile.fullName.isNotEmpty ? profile.fullName[0].toUpperCase() : 'S',
                                                  style: const TextStyle(
                                                    fontSize: 32,
                                                    fontWeight: FontWeight.bold,
                                                    color: AppColors.primary,
                                                  ),
                                                ),
                                              ),
                                            )
                                          : Center(
                                              child: Text(
                                                profile.fullName.isNotEmpty ? profile.fullName[0].toUpperCase() : 'S',
                                                style: const TextStyle(
                                                  fontSize: 32,
                                                  fontWeight: FontWeight.bold,
                                                  color: AppColors.primary,
                                                ),
                                              ),
                                            ),
                                    ),
                                  ),
                                  Positioned(
                                    bottom: 0,
                                    right: 0,
                                    child: Container(
                                      padding: const EdgeInsets.all(6),
                                      decoration: const BoxDecoration(
                                        color: AppColors.primary,
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(Icons.camera_alt, color: Colors.white, size: 16),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Flexible(
                                  child: Text(
                                    profile.fullName,
                                    style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                IconButton(
                                  icon: const Icon(Icons.edit_outlined, size: 18, color: AppColors.primary),
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () => EditProfileSheet.show(context, profile),
                                ),
                              ],
                            ),
                            Text(
                              profile.email,
                              style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
                            ),
                            if (profile.phone.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                profile.phone,
                                style: const TextStyle(fontSize: 13, color: AppColors.textPrimary, fontWeight: FontWeight.w600),
                              ),
                            ],
                            const SizedBox(height: 12),
                            // eKYC Badge
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              decoration: BoxDecoration(
                                color: profile.isSeller ? AppColors.successLight : AppColors.warningLight,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    profile.isSeller ? Icons.verified : Icons.error_outline,
                                    color: profile.isSeller ? AppColors.success : AppColors.warning,
                                    size: 16,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    profile.isSeller ? 'Shop Đã Xác Thực eKYC' : 'Chưa Định Danh Người Bán',
                                    style: TextStyle(
                                      color: profile.isSeller ? AppColors.success : AppColors.warning,
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (profile.createdAt != null) ...[
                              const SizedBox(height: 8),
                              Text(
                                'Thành viên từ: ${dateFormatter.format(profile.createdAt!)}',
                                style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Section: Warehouse / Pickup Address (Lalamove)
                      _buildSectionTitle('Kho Hàng & Giao Vận Lalamove'),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: const BoxDecoration(
                                    color: Color(0xFFEFF6FF),
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(Icons.location_on_outlined, color: AppColors.info, size: 20),
                                ),
                                const SizedBox(width: 10),
                                const Expanded(
                                  child: Text(
                                    'Địa chỉ lấy hàng mặc định',
                                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Text(
                              displayPickupAddress,
                              style: const TextStyle(fontSize: 13, color: AppColors.textPrimary, height: 1.4),
                            ),
                            if ((pickupAddress != null) ||
                                (profile.latitude != null && profile.longitude != null)) ...[
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  const Icon(Icons.gps_fixed, size: 14, color: AppColors.textMuted),
                                  const SizedBox(width: 4),
                                  Text(
                                    'GPS: ${(pickupAddress?.latitude ?? profile.latitude!).toStringAsFixed(4)}, ${(pickupAddress?.longitude ?? profile.longitude!).toStringAsFixed(4)}',
                                    style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
                                  ),
                                ],
                              ),
                            ],
                            if (state.isPickupAddressLocked &&
                                state.pickupLockReason != null) ...[
                              const SizedBox(height: 12),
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
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Icon(
                                      Icons.lock_outline_rounded,
                                      size: 16,
                                      color: Color(0xFFB45309),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        state.pickupLockReason!,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: Color(0xFF92400E),
                                          height: 1.35,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                            const SizedBox(height: 14),
                            SizedBox(
                              width: double.infinity,
                              child: OutlinedButton.icon(
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: AppColors.primary,
                                  side: BorderSide(
                                    color: state.isPickupAddressLocked
                                        ? AppColors.border
                                        : AppColors.primary,
                                  ),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                                ),
                                icon: Icon(
                                  state.isPickupAddressLocked
                                      ? Icons.lock_outline_rounded
                                      : Icons.map_outlined,
                                  size: 18,
                                ),
                                label: Text(
                                  state.isPickupAddressLocked
                                      ? 'Địa Chỉ Kho Đang Tạm Khóa'
                                      : 'Thay Đổi Tọa Độ Trên Bản Đồ',
                                ),
                                onPressed: state.isPickupAddressLocked
                                    ? null
                                    : () async {
                                  final result = await context.push<Map<String, dynamic>?>(
                                    '/seller-address',
                                    extra: {
                                      'initialLat': pickupAddress?.latitude ?? profile.latitude,
                                      'initialLng': pickupAddress?.longitude ?? profile.longitude,
                                      'initialAddress': pickupAddress?.address ?? profile.streetAddress,
                                    },
                                  );
                                  if (result != null) {
                                    final lat = (result['latitude'] as num?)?.toDouble();
                                    final lng = (result['longitude'] as num?)?.toDouble();
                                    if (lat == null || lng == null) {
                                      if (context.mounted) {
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          const SnackBar(
                                            content: Text('Không nhận được tọa độ đã chọn. Vui lòng chọn lại vị trí.'),
                                            backgroundColor: AppColors.error,
                                          ),
                                        );
                                      }
                                      return;
                                    }
                                    final saved = await ref
                                        .read(profileNotifierProvider.notifier)
                                        .updatePickupAddress(lat: lat, lng: lng);
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context).showSnackBar(
                                        SnackBar(
                                          content: Text(saved
                                              ? 'Đã cập nhật kho lấy hàng Lalamove thành công!'
                                              : ref.read(profileNotifierProvider).errorMessage ??
                                                  'Không thể lưu địa chỉ kho. Vui lòng thử lại.'),
                                          backgroundColor: saved ? AppColors.success : AppColors.error,
                                        ),
                                      );
                                    }
                                  }
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),

                      // Section: Settings & Shortcuts
                      _buildSectionTitle('Tài Khoản & Tiện Ích'),
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.border),
                        ),
                        child: Column(
                          children: [
                            _buildSettingsTile(
                              icon: Icons.military_tech_outlined,
                              title: 'Điểm Uy Tín & Vi Phạm',
                              subtitle: 'Xem xếp hạng người bán, cảnh cáo và lịch sử',
                              onTap: () => context.push('/reputation'),
                            ),
                            const Divider(height: 1, indent: 56),
                            _buildSettingsTile(
                              icon: Icons.assignment_return_outlined,
                              title: 'Nợ Cước Vận Chuyển Hoàn Hàng',
                              subtitle: 'Kiện hàng hoàn trả kiểm định & phí vận chuyển',
                              onTap: () => context.push('/return-shipping-debt'),
                            ),
                            const Divider(height: 1, indent: 56),
                            _buildSettingsTile(
                              icon: Icons.lock_outline,
                              title: 'Đổi Mật Khẩu',
                              subtitle: 'Cập nhật mật khẩu bảo mật định kỳ',
                              onTap: () async {
                                final success = await ChangePasswordSheet.show(context);
                                if (success == true && context.mounted) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text('Đổi mật khẩu thành công!'),
                                      backgroundColor: AppColors.success,
                                    ),
                                  );
                                }
                              },
                            ),
                            const Divider(height: 1, indent: 56),
                            _buildSettingsTile(
                              icon: Icons.account_balance_wallet_outlined,
                              title: 'Ví Doanh Thu & Rút Tiền',
                              subtitle: 'Theo dõi số dư khả dụng, phong tỏa và rút tiền',
                              onTap: () => context.push('/wallet'),
                            ),
                            const Divider(height: 1, indent: 56),
                            _buildSettingsTile(
                              icon: Icons.history_rounded,
                              title: 'Lịch Sử Rút Tiền',
                              subtitle: 'Theo dõi lệnh rút ví, biên lai chuyển khoản và đối soát 48h',
                              onTap: () => context.push('/wallet/withdrawals'),
                            ),
                            const Divider(height: 1, indent: 56),
                            _buildSettingsTile(
                              icon: Icons.account_balance_outlined,
                              title: 'Danh Bạ Tài Khoản Ngân Hàng',
                              subtitle: 'Thêm, sửa, xóa và đặt mặc định tài khoản nhận tiền',
                              onTap: () => SavedBankAccountsSheet.show(context),
                            ),
                            const Divider(height: 1, indent: 56),
                            _buildSettingsTile(
                              icon: Icons.stars_outlined,
                              title: 'Gói Tín Dụng SecondLife',
                              subtitle: 'Mua gói tín dụng đăng tin, AI Chat & định giá',
                              onTap: () => context.push('/credits/buy'),
                            ),
                            const Divider(height: 1, indent: 56),
                            _buildSettingsTile(
                              icon: Icons.receipt_long_outlined,
                              title: 'Sổ Lịch Sử Tín Dụng',
                              subtitle: 'Theo dõi biến động lượt đăng tin & AI đã dùng',
                              onTap: () => context.push('/credits/ledger'),
                            ),
                            const Divider(height: 1, indent: 56),
                            _buildSettingsTile(
                              icon: Icons.notifications_none_outlined,
                              title: 'Trung Tâm Thông Báo',
                              subtitle: 'Cài đặt cảnh báo đơn hàng và tin nhắn',
                              onTap: () => context.push('/notifications'),
                            ),
                            const Divider(height: 1, indent: 56),
                            _buildSettingsTile(
                              icon: Icons.gavel_outlined,
                              title: 'Điều Khoản Sử Dụng & Quy Chế Hoạt Động',
                              subtitle: 'Thông tin pháp lý, chính sách Escrow và kiểm định',
                              onTap: () => context.push('/terms-of-service'),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),

                      // Logout Button
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.error,
                          side: const BorderSide(color: AppColors.error),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        icon: const Icon(Icons.logout, size: 18),
                        label: const Text('Đăng Xuất Tài Khoản', style: TextStyle(fontWeight: FontWeight.bold)),
                        onPressed: () async {
                          final confirm = await showDialog<bool>(
                            context: context,
                            builder: (ctx) => AlertDialog(
                              title: const Text('Xác nhận đăng xuất'),
                              content: const Text('Bạn có chắc chắn muốn đăng xuất khỏi ứng dụng người bán không?'),
                              actions: [
                                TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Hủy')),
                                ElevatedButton(
                                  style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
                                  onPressed: () => Navigator.pop(ctx, true),
                                  child: const Text('Đăng xuất', style: TextStyle(color: Colors.white)),
                                ),
                              ],
                            ),
                          );

                          if (confirm == true && context.mounted) {
                            await ref.read(authNotifierProvider.notifier).logout();
                            if (context.mounted) {
                              context.go('/login');
                            }
                          }
                        },
                      ),
                      const SizedBox(height: 16),

                      // App Version Footer
                      const Center(
                        child: Text(
                          'SecondLife Seller App • Phiên bản 1.0.0+1\nNền tảng thanh lý đồ gia dụng cũ thông minh',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 11, color: AppColors.textMuted, height: 1.4),
                        ),
                      ),
                      const SizedBox(height: 24),
                    ],
                  ),
                ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(left: 4, bottom: 8),
      child: Text(
        title,
        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textSecondary),
      ),
    );
  }

  Widget _buildSettingsTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: ListTile(
        leading: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: AppColors.primaryLight.withValues(alpha: 0.5),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: AppColors.primary, size: 20),
        ),
        title: Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
        subtitle: Text(subtitle, style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
        trailing: const Icon(Icons.chevron_right, color: AppColors.textMuted, size: 20),
        onTap: onTap,
      ),
    );
  }
}
