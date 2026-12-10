import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../domain/post_models.dart';
import '../create_listing_providers.dart';

class EditListingDraftScreen extends ConsumerStatefulWidget {
  const EditListingDraftScreen({required this.postId, super.key});

  final String postId;

  @override
  ConsumerState<EditListingDraftScreen> createState() =>
      _EditListingDraftScreenState();
}

class _EditListingDraftScreenState
    extends ConsumerState<EditListingDraftScreen> {
  late Future<Map<String, dynamic>> _detail;
  Map<String, dynamic>? _loadedResponse;
  String? _openErrorMessage;
  bool _openingWizard = false;

  @override
  void initState() {
    super.initState();
    _detail = _load();
  }

  Future<Map<String, dynamic>> _load() =>
      ref.read(postRepositoryProvider).getMyPostDetail(widget.postId);

  Future<void> _openWizard(Map<String, dynamic> response) async {
    final payload = response['data'];
    final listing = payload is Map<String, dynamic> ? payload : response;

    // Web FE parity: check sellerActions.editContent before entering wizard.
    final rawActions = listing['sellerActions'];
    final rawStatus = (listing['status']?.toString() ?? 'DRAFT').toUpperCase();
    final creditCharged = listing['listingCreditCharged'] == true;
    final canEditContent = rawActions is Map<String, dynamic>
        ? rawActions['editContent'] == true
        : (!creditCharged &&
            (rawStatus == 'DRAFT' || rawStatus == 'REJECTED'));
    if (!canEditContent) {
      if (!mounted) return;
      final statusLabel = ListingStatus.fromCode(rawStatus).label;
      setState(() {
        _openingWizard = false;
        _openErrorMessage =
            'Bài đăng đã khóa chỉnh sửa nội dung (trạng thái: $statusLabel). Bạn chỉ có thể cập nhật kích thước kiện hàng hoặc phân loại thiết bị từ danh sách tin đăng.';
      });
      return;
    }

    final imageData = listing['imageUrls'];
    final images = imageData is List
        ? imageData
              .map((value) => value.toString())
              .where((url) => url.isNotEmpty)
              .toList(growable: false)
        : <String>[];

    final parsedWeight =
        int.tryParse(listing['shippingWeight']?.toString() ?? '') ?? 0;
    final parsedLength =
        int.tryParse(listing['shippingLength']?.toString() ?? '') ?? 0;
    final parsedWidth =
        int.tryParse(listing['shippingWidth']?.toString() ?? '') ?? 0;
    final parsedHeight =
        int.tryParse(listing['shippingHeight']?.toString() ?? '') ?? 0;

    final notifier = ref.read(createListingNotifierProvider.notifier);
    notifier.prepareExistingDraftForSubmission(
      postId: widget.postId,
      title: listing['title']?.toString() ?? '',
      description: listing['description']?.toString() ?? '',
      itemCondition:
          listing['itemCondition']?.toString() ??
          listing['conditionGrade']?.toString() ??
          '',
      price: double.tryParse(listing['price']?.toString() ?? '') ?? 0,
      shippingPackage: ShippingPackageModel(
        weightGrams: parsedWeight > 0 ? parsedWeight : 1000,
        lengthCm: parsedLength > 0 ? parsedLength : 20,
        widthCm: parsedWidth > 0 ? parsedWidth : 20,
        heightCm: parsedHeight > 0 ? parsedHeight : 20,
      ),
      imageUrls: images,
      categoryId: listing['categoryId']?.toString(),
      itemId: listing['itemId']?.toString(),
      brand: listing['brand']?.toString(),
      model: listing['model']?.toString(),
      purchasePriceVnd: double.tryParse(
        listing['originalPriceVnd']?.toString() ?? '',
      ),
      purchaseYear: int.tryParse(listing['purchaseYear']?.toString() ?? ''),
      purchaseTimeNote:
          listing['purchaseDate']?.toString() ??
          listing['purchaseTimeNote']?.toString(),
      descriptionAccepted: listing['descriptionAccepted'] == true,
    );
    // Resume the saved questionnaire/session only. The existing-draft branch
    // does not upload images or run the paid vision scan again.
    try {
      final initialized = await notifier.initPost();
      if (!initialized) {
        final message = ref.read(createListingNotifierProvider).errorMessage;
        throw StateError(
          message ?? 'Không thể tiếp tục chỉnh sửa tin đăng lúc này.',
        );
      }
      if (!mounted) return;
      context.pushReplacement('/create-listing');
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _openingWizard = false;
        _openErrorMessage = error.toString().replaceFirst('Bad state: ', '');
      });
    }
  }

  Widget _buildOpenError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.cloud_off_outlined, size: 40),
            const SizedBox(height: 12),
            Text(
              _openErrorMessage ?? 'Không thể mở quy trình chỉnh sửa.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _loadedResponse == null
                  ? null
                  : () {
                      setState(() {
                        _openErrorMessage = null;
                        _openingWizard = true;
                      });
                      _openWizard(_loadedResponse!);
                    },
              icon: const Icon(Icons.refresh),
              label: const Text('Thử lại'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Chỉnh sửa tin đăng')),
      body: FutureBuilder<Map<String, dynamic>>(
        future: _detail,
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.cloud_off_outlined, size: 40),
                    const SizedBox(height: 12),
                    Text(
                      'Không tải được tin đăng: ${snapshot.error}',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: () => setState(() {
                        _openingWizard = false;
                        _detail = _load();
                      }),
                      icon: const Icon(Icons.refresh),
                      label: const Text('Thử lại'),
                    ),
                  ],
                ),
              ),
            );
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          _loadedResponse = snapshot.requireData;
          if (_openErrorMessage != null) return _buildOpenError();
          if (!_openingWizard) {
            _openingWizard = true;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _openWizard(snapshot.requireData);
            });
          }
          return const Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircularProgressIndicator(),
                SizedBox(height: 12),
                Text('Đang mở quy trình chỉnh sửa bản nháp...'),
              ],
            ),
          );
        },
      ),
    );
  }
}
