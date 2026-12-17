import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import '../../../../../core/responsive/responsive.dart';
import 'package:flutter_image_compress/flutter_image_compress.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:secondlife_app_seller/core/theme/app_colors.dart';
import 'package:secondlife_app_seller/shared/widgets/sl_button.dart';
import 'package:secondlife_app_seller/shared/widgets/sl_text_field.dart';
import 'package:secondlife_app_seller/features/catalog/domain/catalog_models.dart';
import 'package:secondlife_app_seller/features/catalog/presentation/catalog_providers.dart';
import 'package:secondlife_app_seller/features/credits/presentation/credit_providers.dart';
import 'package:secondlife_app_seller/features/listings/domain/post_models.dart';
import 'package:secondlife_app_seller/features/listings/presentation/create_listing_providers.dart';

class Step1PhotosInit extends ConsumerStatefulWidget {
  const Step1PhotosInit({super.key});

  @override
  ConsumerState<Step1PhotosInit> createState() => _Step1PhotosInitState();
}

class _Step1PhotosInitState extends ConsumerState<Step1PhotosInit> {
  final ImagePicker _picker = ImagePicker();
  final ScrollController _scrollController = ScrollController();
  final _brandController = TextEditingController();
  final _purchasePriceController = TextEditingController();
  final _purchaseTimeNoteController = TextEditingController();
  final _productSearchController = TextEditingController();
  final _weightController = TextEditingController();
  final _lengthController = TextEditingController();
  final _widthController = TextEditingController();
  final _heightController = TextEditingController();
  String _weightUnit = 'g';
  String _dimensionUnit = 'cm';
  List<({CategoryModel category, ItemModel item})> _productMatches = [];
  bool _isSearchingProducts = false;
  int _productSearchToken = 0;

  final List<Map<String, dynamic>> _packagePresets = [
    {'name': 'Nồi chiên / Nồi cơm', 'w': 3000, 'l': 30, 'wid': 30, 'h': 35},
    {'name': 'Lò vi sóng', 'w': 12000, 'l': 50, 'wid': 40, 'h': 35},
    {'name': 'Quạt cây đứng', 'w': 5000, 'l': 45, 'wid': 45, 'h': 85},
    {'name': 'Máy hút bụi', 'w': 4000, 'l': 40, 'wid': 30, 'h': 30},
    {
      'name': 'Máy giặt / Tủ lạnh mini',
      'w': 28000,
      'l': 60,
      'wid': 60,
      'h': 85,
    },
  ];

  final List<String> _popularBrands = [
    'Panasonic',
    'Electrolux',
    'Sunhouse',
    'Philips',
    'BlueStone',
    'Sharp',
    'Kangaroo',
    'Cuckoo',
    'Lock&Lock',
    'Tefal',
    'Toshiba',
    'Samsung',
    'LG',
  ];

  @override
  void initState() {
    super.initState();
    final state = ref.read(createListingNotifierProvider);
    _brandController.text = state.brand;
    final initialPrice = state.postId != null
        ? state.userPriceVnd
        : state.purchasePriceVnd;
    if (initialPrice > 0) {
      _purchasePriceController.text = _formatVnd(initialPrice.toInt());
    }
    _purchaseTimeNoteController.text = state.purchaseTimeNote;
    final pkg = state.shippingPackage;
    _weightUnit = state.packageWeightUnit;
    _dimensionUnit = state.packageDimensionUnit;
    _weightController.text = _formatInput(
      pkg.weightGrams / (_weightUnit == 'kg' ? 1000 : 1),
      _weightUnit == 'kg' ? 3 : 0,
    );
    _lengthController.text = _formatInput(
      pkg.lengthCm / (_dimensionUnit == 'm' ? 100 : 1),
      _dimensionUnit == 'm' ? 2 : 0,
    );
    _widthController.text = _formatInput(
      pkg.widthCm / (_dimensionUnit == 'm' ? 100 : 1),
      _dimensionUnit == 'm' ? 2 : 0,
    );
    _heightController.text = _formatInput(
      pkg.heightCm / (_dimensionUnit == 'm' ? 100 : 1),
      _dimensionUnit == 'm' ? 2 : 0,
    );
    final selectedItemId = state.itemId;
    if (selectedItemId != null && selectedItemId.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => _restoreProductSearch(selectedItemId),
      );
    }
  }

  @override
  void dispose() {
    _brandController.dispose();
    _purchasePriceController.dispose();
    _purchaseTimeNoteController.dispose();
    _productSearchController.dispose();
    _weightController.dispose();
    _lengthController.dispose();
    _widthController.dispose();
    _heightController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _syncPackage() {
    final w =
        parseParcelBaseInteger(
          _weightController.text,
          _weightUnit == 'kg' ? 3 : 0,
        ) ??
        0;
    final dimDecimals = _dimensionUnit == 'm' ? 2 : 0;
    final l = parseParcelBaseInteger(_lengthController.text, dimDecimals) ?? 0;
    final wid = parseParcelBaseInteger(_widthController.text, dimDecimals) ?? 0;
    final h = parseParcelBaseInteger(_heightController.text, dimDecimals) ?? 0;

    ref
        .read(createListingNotifierProvider.notifier)
        .setShippingPackage(
          ShippingPackageModel(
            weightGrams: w,
            lengthCm: l,
            widthCm: wid,
            heightCm: h,
          ),
        );
  }

  void _applyPreset(Map<String, dynamic> p) {
    final weightGrams = p['w'] as int;
    final lengthCm = p['l'] as int;
    final widthCm = p['wid'] as int;
    final heightCm = p['h'] as int;
    setState(() {
      _weightController.text = _formatInput(
        weightGrams / (_weightUnit == 'kg' ? 1000 : 1),
        _weightUnit == 'kg' ? 3 : 0,
      );
      final factor = _dimensionUnit == 'm' ? 100 : 1;
      final digits = _dimensionUnit == 'm' ? 2 : 0;
      _lengthController.text = _formatInput(lengthCm / factor, digits);
      _widthController.text = _formatInput(widthCm / factor, digits);
      _heightController.text = _formatInput(heightCm / factor, digits);
    });
    _syncPackage();
  }

  String _formatInput(double value, int decimalPlaces) {
    if (decimalPlaces == 0) return value.round().toString();
    return value
        .toStringAsFixed(decimalPlaces)
        .replaceFirst(RegExp(r'0+$'), '')
        .replaceFirst(RegExp(r'\.$'), '');
  }

  String _convertUnitText(
    String text,
    int oldUnitsPerBase,
    int newUnitsPerBase,
    int decimalPlaces,
  ) {
    final value = double.tryParse(text.trim().replaceAll(',', '.'));
    if (value == null) return text;
    return _formatInput(
      value * oldUnitsPerBase / newUnitsPerBase,
      decimalPlaces,
    );
  }

  void _changeWeightUnit(String unit) {
    if (unit == _weightUnit) return;
    setState(() {
      _weightController.text = _convertUnitText(
        _weightController.text,
        _weightUnit == 'kg' ? 1000 : 1,
        unit == 'kg' ? 1000 : 1,
        unit == 'kg' ? 3 : 0,
      );
      _weightUnit = unit;
    });
    ref
        .read(createListingNotifierProvider.notifier)
        .setPackageUnits(weightUnit: unit);
    _syncPackage();
  }

  void _changeDimensionUnit(String unit) {
    if (unit == _dimensionUnit) return;
    setState(() {
      final oldFactor = _dimensionUnit == 'm' ? 100 : 1;
      final newFactor = unit == 'm' ? 100 : 1;
      final decimalPlaces = unit == 'm' ? 2 : 0;
      _lengthController.text = _convertUnitText(
        _lengthController.text,
        oldFactor,
        newFactor,
        decimalPlaces,
      );
      _widthController.text = _convertUnitText(
        _widthController.text,
        oldFactor,
        newFactor,
        decimalPlaces,
      );
      _heightController.text = _convertUnitText(
        _heightController.text,
        oldFactor,
        newFactor,
        decimalPlaces,
      );
      _dimensionUnit = unit;
    });
    ref
        .read(createListingNotifierProvider.notifier)
        .setPackageUnits(dimensionUnit: unit);
    _syncPackage();
  }

  Widget _unitPicker({
    required String value,
    required List<String> units,
    required ValueChanged<String> onChanged,
  }) {
    return DropdownButtonHideUnderline(
      child: DropdownButton<String>(
        value: value,
        isDense: true,
        items: units
            .map((unit) => DropdownMenuItem(value: unit, child: Text(unit)))
            .toList(),
        onChanged: (unit) {
          if (unit != null) onChanged(unit);
        },
      ),
    );
  }

  Future<void> _restoreProductSearch(String itemId) async {
    final categories = await ref.read(categoriesProvider.future);
    for (final category in categories) {
      final items = await ref.read(itemsByCategoryProvider(category.id).future);
      ItemModel? match;
      for (final item in items) {
        if (item.id == itemId) {
          match = item;
          break;
        }
      }
      if (match != null && mounted) {
        _productSearchController.text = match.name;
        return;
      }
    }
  }

  Future<void> _searchProducts(String query) async {
    final token = ++_productSearchToken;
    if (query.trim().length < 2) {
      setState(() {
        _productMatches = [];
        _isSearchingProducts = false;
      });
      return;
    }
    setState(() {
      _isSearchingProducts = true;
    });
    final categories = await ref.read(categoriesProvider.future);
    final groups = await Future.wait(
      categories.map(
        (category) async => (
          category: category,
          items: await ref.read(itemsByCategoryProvider(category.id).future),
        ),
      ),
    );
    final needle = query.trim().toLowerCase();
    final matches = <({CategoryModel category, ItemModel item})>[];
    for (final group in groups) {
      for (final item in group.items) {
        if (item.name.toLowerCase().contains(needle)) {
          matches.add((category: group.category, item: item));
        }
      }
    }
    if (mounted && token == _productSearchToken) {
      setState(() {
        _productMatches = matches.take(8).toList();
        _isSearchingProducts = false;
      });
    }
  }

  void _selectProduct(CategoryModel category, ItemModel item) {
    ref
        .read(createListingNotifierProvider.notifier)
        .updateBasicSpecs(
          categoryId: category.id,
          itemId: item.id,
          itemInspectionSupported: item.inspectionSupported,
          itemMandatoryHighValueInspection: item.mandatoryHighValueInspection,
        );
    _productSearchController.text = item.name;
    setState(() => _productMatches = []);
  }

  String _formatDate(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';

  String get _purchaseDateLabel {
    final date = DateTime.tryParse(_purchaseTimeNoteController.text);
    return date == null
        ? 'Chọn ngày, tháng, năm mua'
        : 'Ngày mua: ${_formatDate(date)}';
  }

  DateTime _monthsAgo(DateTime date, int months) {
    final targetMonth = date.month - months;
    final firstOfTarget = DateTime(date.year, targetMonth, 1);
    final lastDay = DateTime(
      firstOfTarget.year,
      firstOfTarget.month + 1,
      0,
    ).day;
    return DateTime(
      firstOfTarget.year,
      firstOfTarget.month,
      date.day.clamp(1, lastDay).toInt(),
    );
  }

  Future<void> _choosePurchaseDate() async {
    final now = DateTime.now();
    final yesterday = DateTime(
      now.year,
      now.month,
      now.day,
    ).subtract(const Duration(days: 1));
    final initial =
        DateTime.tryParse(_purchaseTimeNoteController.text) ?? yesterday;
    final clampedInitial = initial.isAfter(yesterday)
        ? yesterday
        : (initial.isBefore(DateTime(1990)) ? DateTime(1990) : initial);
    final selected = await showDatePicker(
      context: context,
      initialDate: clampedInitial,
      firstDate: DateTime(1990),
      lastDate: yesterday,
      helpText: 'Chọn ngày mua sản phẩm (trước hôm nay)',
      cancelText: 'Hủy',
      confirmText: 'Chọn ngày',
    );
    if (selected == null || !mounted) return;
    _purchaseTimeNoteController.text = selected.toIso8601String().substring(
      0,
      10,
    );
    final notifier = ref.read(createListingNotifierProvider.notifier);
    notifier.setPurchaseYear(selected.year);
    notifier.setPurchaseTimeNote(_purchaseTimeNoteController.text);
  }

  void _setPurchaseDate(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final dateOnly = DateTime(date.year, date.month, date.day);
    if (!dateOnly.isBefore(today)) return;
    _purchaseTimeNoteController.text = dateOnly.toIso8601String().substring(
      0,
      10,
    );
    final notifier = ref.read(createListingNotifierProvider.notifier);
    notifier.setPurchaseYear(dateOnly.year);
    notifier.setPurchaseTimeNote(_purchaseTimeNoteController.text);
  }

  bool _validateStep1BeforeInit({required bool isExistingDraft}) {
    _syncInputs();
    final state = ref.read(createListingNotifierProvider);
    if (state.categoryId == null || state.categoryId!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Vui lòng chọn Danh Mục Thiết Bị trước khi tiếp tục.'),
          backgroundColor: AppColors.error,
        ),
      );
      return false;
    }
    final itemsForCategory =
        ref.read(itemsByCategoryProvider(state.categoryId!)).asData?.value ??
        const <ItemModel>[];
    if (itemsForCategory.isNotEmpty &&
        (state.itemId == null || state.itemId!.isEmpty)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Vui lòng chọn Loại Thiết Bị cụ thể trong danh mục.'),
          backgroundColor: AppColors.error,
        ),
      );
      return false;
    }
    if (!isExistingDraft && _brandController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Vui lòng nhập Thương hiệu thiết bị hoặc chọn gợi ý có sẵn.',
          ),
          backgroundColor: AppColors.error,
        ),
      );
      return false;
    }
    if (!isExistingDraft) {
      final parsedDate = DateTime.tryParse(_purchaseTimeNoteController.text.trim());
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      if (parsedDate == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Vui lòng chọn Thời điểm mua sản phẩm.'),
            backgroundColor: AppColors.error,
          ),
        );
        return false;
      }
      final day = DateTime(parsedDate.year, parsedDate.month, parsedDate.day);
      if (!day.isBefore(today)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Ngày mua sản phẩm phải là ngày trong quá khứ (trước hôm nay).',
            ),
            backgroundColor: AppColors.error,
          ),
        );
        return false;
      }
      if (day.year < 1990) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Thời gian mua không hợp lý (tối thiểu từ năm 1990).'),
            backgroundColor: AppColors.error,
          ),
        );
        return false;
      }
    }
    final price = _parseVnd(_purchasePriceController.text).toDouble();
    if (isExistingDraft && price <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Vui lòng nhập giá bán sản phẩm.'),
          backgroundColor: AppColors.error,
        ),
      );
      return false;
    }
    if (price > 0 &&
        (price < CreateListingState.minSellingPriceVnd ||
            price > CreateListingState.maxSellingPriceVnd)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Giá sản phẩm phải nằm trong khoảng 1.000đ đến 1.000.000.000đ.',
          ),
          backgroundColor: AppColors.error,
        ),
      );
      return false;
    }
    final latestState = ref.read(createListingNotifierProvider);
    final pkg = latestState.shippingPackage;
    final minDim = latestState.vehicleCatalog?.minDimensionCm ?? 1;
    if (pkg.weightGrams < 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Vui lòng nhập trọng lượng kiện hàng (≥ 1g).'),
          backgroundColor: AppColors.error,
        ),
      );
      return false;
    }
    if (pkg.lengthCm < minDim ||
        pkg.widthCm < minDim ||
        pkg.heightCm < minDim) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Vui lòng nhập đủ Dài, Rộng, Cao kiện hàng (tối thiểu $minDim cm).',
          ),
          backgroundColor: AppColors.error,
        ),
      );
      return false;
    }
    if (latestState.isLengthLessThanWidth) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Chiều dài phải lớn hơn hoặc bằng chiều rộng (Dài ≥ Rộng).',
          ),
          backgroundColor: AppColors.error,
        ),
      );
      return false;
    }
    if (latestState.vehicleCatalog != null &&
        latestState.vehicleCatalog!.vehicles.isNotEmpty &&
        latestState.fittingVehicles.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Kích thước/trọng lượng kiện hàng vượt quá giới hạn phương tiện Lalamove hỗ trợ.',
          ),
          backgroundColor: AppColors.error,
        ),
      );
      return false;
    }
    return true;
  }

  Future<void> _startManualInit() async {
    final isExistingDraft =
        ref.read(createListingNotifierProvider).postId != null;
    if (!_validateStep1BeforeInit(isExistingDraft: isExistingDraft)) return;
    final ok = await ref
        .read(createListingNotifierProvider.notifier)
        .initPost(mode: 'manual');
    if (!ok && mounted) {
      final err =
          ref.read(createListingNotifierProvider).errorMessage ??
          'Không thể khởi tạo tin đăng.';
      _handleInitPostError(err);
    }
  }

  void _syncInputs() {
    ref
        .read(createListingNotifierProvider.notifier)
        .updateBasicSpecs(brand: _brandController.text.trim());
    final isExistingDraft =
        ref.read(createListingNotifierProvider).postId != null;
    final price = _parseVnd(_purchasePriceController.text).toDouble();
    if (isExistingDraft) {
      ref.read(createListingNotifierProvider.notifier).setUserPrice(price);
    } else {
      ref.read(createListingNotifierProvider.notifier).setPurchasePrice(price);
    }
    ref
        .read(createListingNotifierProvider.notifier)
        .setPurchaseTimeNote(_purchaseTimeNoteController.text.trim());
    _syncPackage();
  }

  int _parseVnd(String value) =>
      int.tryParse(value.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;

  String _formatVnd(int value) =>
      NumberFormat.decimalPattern('vi_VN').format(value);

  void _onPurchasePriceChanged(String value) {
    final notifier = ref.read(createListingNotifierProvider.notifier);
    final price = _parseVnd(value).toDouble();
    if (ref.read(createListingNotifierProvider).postId != null) {
      notifier.setUserPrice(price);
    } else {
      notifier.setPurchasePrice(price);
    }
  }

  Future<void> _pickImage(int index, ImageSource source) async {
    final scrollOffset = _scrollController.hasClients
        ? _scrollController.offset
        : 0.0;
    try {
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: 1280,
        maxHeight: 1280,
        imageQuality: 85,
      );
      if (picked != null) {
        File finalFile = File(picked.path);
        try {
          final tempDir = await getTemporaryDirectory();
          final targetPath =
              '${tempDir.path}/listing_photo_${DateTime.now().millisecondsSinceEpoch}_$index.jpg';
          final compressed = await FlutterImageCompress.compressAndGetFile(
            picked.path,
            targetPath,
            format: CompressFormat.jpeg,
            quality: 85,
            minWidth: 1080,
            minHeight: 1080,
            keepExif: false,
          );
          if (compressed != null && await File(compressed.path).exists()) {
            finalFile = File(compressed.path);
          }
        } catch (_) {}

        final bytes = await finalFile.length();
        if (bytes > 10 * 1024 * 1024) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Dung lượng ảnh vượt quá 10MB. Vui lòng chọn ảnh nhỏ hơn.',
                ),
                backgroundColor: AppColors.error,
              ),
            );
          }
          return;
        }
        final currentPhotos = List<File>.from(
          ref.read(createListingNotifierProvider).photos,
        );
        if (index < currentPhotos.length) {
          currentPhotos[index] = finalFile;
        } else {
          currentPhotos.add(finalFile);
        }
        ref
            .read(createListingNotifierProvider.notifier)
            .setPhotos(currentPhotos);
        _restoreScrollOffset(scrollOffset);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Lỗi chọn ảnh: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  Future<void> _pickMultipleImages() async {
    final scrollOffset = _scrollController.hasClients
        ? _scrollController.offset
        : 0.0;
    try {
      final pickedFiles = await _picker.pickMultiImage(
        maxWidth: 1280,
        maxHeight: 1280,
        imageQuality: 85,
      );
      if (pickedFiles.isEmpty) return;

      final listingState = ref.read(createListingNotifierProvider);
      final currentPhotos = List<File>.from(listingState.photos);
      final remainingSlots =
          6 - currentPhotos.length - listingState.existingPhotoUrls.length;
      if (remainingSlots <= 0) {
        _showPhotoLimitMessage();
        return;
      }

      final filesToAdd = pickedFiles.take(remainingSlots).toList();
      var rejectedBySize = 0;
      for (final picked in filesToAdd) {
        File finalFile = File(picked.path);
        try {
          final tempDir = await getTemporaryDirectory();
          final targetPath =
              '${tempDir.path}/listing_photo_${DateTime.now().microsecondsSinceEpoch}_${currentPhotos.length}.jpg';
          final compressed = await FlutterImageCompress.compressAndGetFile(
            picked.path,
            targetPath,
            format: CompressFormat.jpeg,
            quality: 85,
            minWidth: 1080,
            minHeight: 1080,
            keepExif: false,
          );
          if (compressed != null && await File(compressed.path).exists()) {
            finalFile = File(compressed.path);
          }
        } catch (_) {}

        if (await finalFile.length() > 10 * 1024 * 1024) {
          rejectedBySize++;
          continue;
        }
        currentPhotos.add(finalFile);
      }

      if (currentPhotos.length == listingState.photos.length) {
        if (rejectedBySize > 0) {
          _showOversizedPhotosMessage();
        } else {
          _showPhotoLimitMessage();
        }
        return;
      }
      ref.read(createListingNotifierProvider.notifier).setPhotos(currentPhotos);
      _restoreScrollOffset(scrollOffset);
      if (pickedFiles.length > filesToAdd.length && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Tối đa 6 ảnh. Các ảnh đầu tiên đã được thêm vào ô còn trống.',
            ),
          ),
        );
      }
      if (rejectedBySize > 0 && mounted) _showOversizedPhotosMessage();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Lỗi chọn ảnh: $e'),
            backgroundColor: AppColors.error,
          ),
        );
      }
    }
  }

  void _restoreScrollOffset(double offset) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      final position = _scrollController.position;
      _scrollController.jumpTo(
        offset.clamp(position.minScrollExtent, position.maxScrollExtent),
      );
    });
  }

  void _showPhotoLimitMessage() {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Bạn đã chọn đủ 6 ảnh sản phẩm.')),
    );
  }

  void _showOversizedPhotosMessage() {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Một số ảnh vượt quá 10MB nên không được thêm.'),
        backgroundColor: AppColors.error,
      ),
    );
  }

  void _showImageSourceDialog(int index) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 16.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(
                  Icons.camera_alt_outlined,
                  color: AppColors.primary,
                ),
                title: const Text('Chụp ảnh thực tế bằng Camera'),
                onTap: () {
                  Navigator.pop(context);
                  _pickImage(index, ImageSource.camera);
                },
              ),
              ListTile(
                leading: const Icon(
                  Icons.photo_library_outlined,
                  color: AppColors.primary,
                ),
                title: const Text('Chọn một ảnh từ Thư viện'),
                onTap: () {
                  Navigator.pop(context);
                  _pickImage(index, ImageSource.gallery);
                },
              ),
              ListTile(
                leading: const Icon(
                  Icons.collections_outlined,
                  color: AppColors.primary,
                ),
                title: const Text('Chọn nhiều ảnh, tự xếp vào ô trống'),
                onTap: () {
                  Navigator.pop(context);
                  _pickMultipleImages();
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _removePhoto(int index) {
    final currentPhotos = List<File>.from(
      ref.read(createListingNotifierProvider).photos,
    );
    if (index < currentPhotos.length) {
      currentPhotos.removeAt(index);
      ref.read(createListingNotifierProvider.notifier).setPhotos(currentPhotos);
    }
  }

  void _handleInitPostError(String errMsg) {
    final lower = errMsg.toLowerCase();
    if (lower.contains('không khớp thương hiệu') ||
        lower.contains('detected_brand')) {
      final match = RegExp(
        r'\[DETECTED_BRAND:\s*([^\]]+)\]',
        caseSensitive: false,
      ).firstMatch(errMsg);
      final detectedBrand = match?.group(1)?.trim() ?? 'Thương hiệu nhận diện';
      _showBrandMismatchDialog(detectedBrand, errMsg);
      return;
    }

    if (lower.contains('insufficient_credit') ||
        lower.contains('hết lượt') ||
        lower.contains('không đủ lượt')) {
      _showNoCreditsDialog();
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(errMsg),
        backgroundColor: AppColors.error,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  void _showBrandMismatchDialog(String detectedBrand, String rawErr) {
    final currentBrand = ref.read(createListingNotifierProvider).brand;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(
              Icons.warning_amber_rounded,
              color: AppColors.warning,
              size: 28,
            ),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Hình ảnh không khớp thương hiệu',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Hệ thống AI nhận diện hình ảnh của bạn có logo hoặc đặc điểm thuộc thương hiệu khác với thương hiệu bạn đã nhập.',
                style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
              ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.primaryLight.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: AppColors.primary.withValues(alpha: 0.4),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Text(
                        'AI phát hiện: ',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Expanded(
                        child: Text(
                          detectedBrand,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.bold,
                            color: AppColors.primary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (currentBrand.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Text(
                          'Bạn đã chọn: ',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Expanded(
                          child: Text(
                            currentBrand,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: AppColors.error,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: const Text(
              'Chọn lại ảnh khác',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            onPressed: () async {
              Navigator.pop(dialogCtx);
              _brandController.text = detectedBrand;
              ref
                  .read(createListingNotifierProvider.notifier)
                  .updateBasicSpecs(brand: detectedBrand);
              final ok = await ref
                  .read(createListingNotifierProvider.notifier)
                  .initPost(mode: 'ai');
              if (!ok && mounted) {
                final err =
                    ref.read(createListingNotifierProvider).errorMessage ?? '';
                _handleInitPostError(err);
              }
            },
            child: Text(
              'Đổi thành $detectedBrand & Tiếp tục',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showNoCreditsDialog() {
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.stars_rounded, color: AppColors.error, size: 28),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Hết lượt sử dụng AI',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
        content: const Text(
          'Tài khoản của bạn đã hết lượt AI để phân tích hình ảnh và hỗ trợ đăng bài. Bạn có thể nạp thêm lượt hoặc bỏ qua trợ lý AI để tự nhập thông số thiết bị.',
          style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(dialogCtx);
              _startManualInit();
            },
            child: const Text(
              'Tự Đăng Bài (0 Credit)',
              style: TextStyle(color: AppColors.primary),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.primary,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            onPressed: () {
              Navigator.pop(dialogCtx);
              context.push('/credits/buy');
            },
            child: const Text(
              'Nạp Thêm Lượt',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showAiScanConfirmModal() {
    final state = ref.read(createListingNotifierProvider);
    final scrollOffset = _scrollController.hasClients
        ? _scrollController.offset
        : 0.0;
    final isExistingDraft = state.postId != null;
    final creditState = ref.read(creditNotifierProvider);
    final categories = ref.read(categoriesProvider).value ?? [];
    final categoryName = categories
        .firstWhere(
          (c) => c.id == state.categoryId,
          orElse: () => const CategoryModel(id: '', name: 'Thiết bị gia dụng'),
        )
        .name;
    final brand = state.brand.trim().isNotEmpty
        ? state.brand.trim()
        : 'Chưa điền thương hiệu';

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        contentPadding: const EdgeInsets.all(20),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
              height: 56,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Colors.amber, AppColors.primary],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: AppColors.primary.withValues(alpha: 0.3),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: const Icon(
                Icons.auto_awesome,
                color: Colors.white,
                size: 28,
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                color: Colors.amber.shade100,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.amber.shade300),
              ),
              child: Text(
                'Chi Phí: 1 Credit AI Chat',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  color: Colors.amber.shade900,
                ),
              ),
            ),
            const SizedBox(height: 10),
            Text(
              isExistingDraft
                  ? 'Tạo câu hỏi AI cho bản nháp này?'
                  : 'Xác Nhận Quét Hình Ảnh Bằng AI?',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 14),

            // Summary table
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                children: [
                  _buildSummaryRow('Danh mục:', categoryName),
                  const Divider(height: 12),
                  _buildSummaryRow('Thương hiệu:', brand, isHighlight: true),
                  const Divider(height: 12),
                  _buildSummaryRow(
                    'Số lượng ảnh:',
                    '${state.photos.length + state.existingPhotoUrls.length} ảnh',
                  ),
                  const Divider(height: 12),
                  _buildSummaryRow(
                    'Số dư AI Chat:',
                    '${creditState.balance.chatCredits} lượt',
                    isSuccess: true,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Warning Banner: Resource Consumption
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.amber.shade50,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.amber.shade200),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.warning_amber_rounded,
                    size: 16,
                    color: Colors.amber.shade800,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      isExistingDraft
                          ? 'Bản nháp đã có sẵn. Tiếp tục sẽ mở bộ câu hỏi và phần mô tả; không quét lại ảnh sản phẩm.'
                          : 'Lưu ý: Quá trình quét ảnh tiêu tốn tài nguyên AI thực tế. Nếu thông tin bạn nhập (loại máy hoặc thương hiệu) không khớp với ảnh, 1 credit vẫn sẽ bị trừ. Vui lòng đảm bảo thông tin trên là chính xác!',
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.amber.shade900,
                        height: 1.3,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),

            // Warning Banner: Locked Step 1
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.red.shade200),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.lock_outline,
                    size: 16,
                    color: Colors.red.shade700,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      isExistingDraft
                          ? 'Bản nháp và ảnh hiện có sẽ được giữ nguyên. Bạn có thể quay lại bước này để cập nhật thông tin sản phẩm.'
                          : 'Không thể quay lại: Sau khi xác nhận quét AI và chuyển sang Bước 2, bạn sẽ không thể quay lại Bước 1 để thay đổi danh mục hoặc chọn lại ảnh sản phẩm.',
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.red.shade900,
                        height: 1.3,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
          ),
        ),
        actions: [
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(dialogCtx),
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: const Text(
                    'Kiểm Tra Lại',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () async {
                    Navigator.pop(dialogCtx);
                    final initFuture = ref
                        .read(createListingNotifierProvider.notifier)
                        .initPost();
                    _restoreScrollOffset(scrollOffset);
                    final ok = await initFuture;
                    if (!ok && mounted) {
                      _restoreScrollOffset(scrollOffset);
                      final err =
                          ref
                              .read(createListingNotifierProvider)
                              .errorMessage ??
                          '';
                      _handleInitPostError(err);
                    }
                  },
                  icon: const Icon(
                    Icons.auto_awesome,
                    size: 14,
                    color: Colors.white,
                  ),
                  label: Text(
                    isExistingDraft
                        ? 'Tiếp tục chỉnh sửa'
                        : 'Xác Nhận & Quét (-1)',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    padding: const EdgeInsets.symmetric(vertical: 11),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryRow(
    String label,
    String value, {
    bool isHighlight = false,
    bool isSuccess = false,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          flex: 4,
          child: Text(
            label,
            softWrap: true,
            style: const TextStyle(
              fontSize: 11,
              color: AppColors.textSecondary,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          flex: 6,
          child: Text(
            value,
            softWrap: true,
            textAlign: TextAlign.end,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: isHighlight
                  ? AppColors.primary
                  : isSuccess
                  ? Colors.green.shade700
                  : AppColors.textPrimary,
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(createListingNotifierProvider);
    final photos = state.photos;
    final isExistingDraft = state.postId != null;
    final canContinue = isExistingDraft
        ? state.existingPhotoUrls.isNotEmpty || photos.length >= 3
        : photos.length >= 3;
    final totalPhotoCount = photos.length + state.existingPhotoUrls.length;
    final categoriesAsync = ref.watch(categoriesProvider);
    final selectedCategoryId = state.categoryId ?? '';
    final itemsAsync = ref.watch(itemsByCategoryProvider(selectedCategoryId));

    return SingleChildScrollView(
      key: const PageStorageKey<String>('seller-create-listing-step-1'),
      controller: _scrollController,
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (isExistingDraft && state.existingPhotoUrls.isNotEmpty) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Ảnh đang có trong bản nháp',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 86,
                    child: ListView.separated(
                      scrollDirection: Axis.horizontal,
                      itemCount: state.existingPhotoUrls.length,
                      separatorBuilder: (_, _) => const SizedBox(width: 8),
                      itemBuilder: (context, index) => ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.network(
                          state.existingPhotoUrls[index],
                          width: 86,
                          height: 86,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => Container(
                            width: 86,
                            color: AppColors.divider,
                            child: const Icon(Icons.broken_image_outlined),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
          ],
          // Banner tip
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.primaryLight.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: AppColors.primary.withValues(alpha: 0.3),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.auto_awesome,
                  color: AppColors.primary,
                  size: 22,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        isExistingDraft
                            ? 'Hoàn Thiện Bản Nháp Với AI'
                            : 'AI Vision Nhận Diện Thiết Bị',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                          color: AppColors.primary,
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        isExistingDraft
                            ? 'Kiểm tra lại thông tin sản phẩm, ngày mua và ảnh hiện có. AI sẽ gợi ý bộ câu hỏi để bạn bổ sung mô tả trước khi tiếp tục.'
                            : 'Chọn danh mục và chụp đủ tối thiểu 3 ảnh rõ nét (đặc biệt là tem thông số) để trợ lý AI tự động nhận diện model, năm sản xuất và gợi ý mô tả chi tiết.',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Category & Item Selector Card
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color:
                    (state.errorMessage != null &&
                        (state.categoryId == null || state.categoryId!.isEmpty))
                    ? AppColors.error
                    : AppColors.border,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Tìm sản phẩm nhanh',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _productSearchController,
                  onChanged: _searchProducts,
                  decoration: InputDecoration(
                    hintText: 'VD: Tủ lạnh, máy giặt, nồi chiên...',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _productSearchController.text.isEmpty
                        ? null
                        : IconButton(
                            icon: const Icon(Icons.close),
                            onPressed: () {
                              _productSearchController.clear();
                              setState(() => _productMatches = []);
                            },
                          ),
                    filled: true,
                    fillColor: Colors.grey.shade50,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
                if (_isSearchingProducts)
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: LinearProgressIndicator(),
                  ),
                if (_productMatches.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(top: 6),
                    constraints: const BoxConstraints(maxHeight: 220),
                    decoration: BoxDecoration(
                      border: Border.all(color: AppColors.border),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: ListView.separated(
                      shrinkWrap: true,
                      itemCount: _productMatches.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final result = _productMatches[index];
                        return ListTile(
                          dense: true,
                          title: Text(result.item.name),
                          subtitle: Text(result.category.name),
                          onTap: () =>
                              _selectProduct(result.category, result.item),
                        );
                      },
                    ),
                  ),
                if (_productSearchController.text.trim().length >= 2 &&
                    !_isSearchingProducts &&
                    _productMatches.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 6),
                    child: Text(
                      'Chưa tìm thấy sản phẩm phù hợp.',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                const Divider(height: 24),
                const Row(
                  children: [
                    Icon(
                      Icons.category_outlined,
                      size: 18,
                      color: AppColors.primary,
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Danh Mục Thiết Bị Gia Dụng *',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                categoriesAsync.when(
                  data: (categories) => DropdownButtonFormField<String>(
                    key: ValueKey('cat-${state.categoryId ?? ''}'),
                    isExpanded: true,
                    decoration: InputDecoration(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(color: AppColors.border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(color: AppColors.border),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: const BorderSide(
                          color: AppColors.primary,
                          width: 1.5,
                        ),
                      ),
                      filled: true,
                      fillColor: Colors.grey.shade50,
                      hintText: 'Chọn danh mục thiết bị',
                      hintStyle: const TextStyle(
                        fontSize: 13,
                        color: AppColors.textMuted,
                      ),
                    ),
                    initialValue:
                        categories.any((c) => c.id == state.categoryId)
                        ? state.categoryId
                        : null,
                    items: categories.map((cat) {
                      return DropdownMenuItem<String>(
                        value: cat.id,
                        child: Text(
                          cat.name,
                          style: const TextStyle(fontSize: 13),
                          overflow: TextOverflow.ellipsis,
                        ),
                      );
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) {
                        ref
                            .read(createListingNotifierProvider.notifier)
                            .updateBasicSpecs(categoryId: val, itemId: '');
                      }
                    },
                  ),
                  loading: () => const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8.0),
                    child: LinearProgressIndicator(),
                  ),
                  error: (err, stack) => Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Không thể tải danh mục. Vui lòng kiểm tra kết nối.',
                          style: TextStyle(color: AppColors.error, fontSize: 12),
                        ),
                      ),
                      TextButton(
                        onPressed: () => ref.invalidate(categoriesProvider),
                        child: const Text('Thử lại'),
                      ),
                    ],
                  ),
                ),

                if (selectedCategoryId.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  itemsAsync.when(
                    data: (items) {
                      if (items.isEmpty) return const SizedBox.shrink();
                      return Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Loại Thiết Bị Cụ Thể *',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          DropdownButtonFormField<String>(
                            key: ValueKey(
                              'item-$selectedCategoryId-${state.itemId ?? ''}',
                            ),
                            isExpanded: true,
                            decoration: InputDecoration(
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                                borderSide: const BorderSide(
                                  color: AppColors.border,
                                ),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                                borderSide: const BorderSide(
                                  color: AppColors.border,
                                ),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(10),
                                borderSide: const BorderSide(
                                  color: AppColors.primary,
                                  width: 1.5,
                                ),
                              ),
                              filled: true,
                              fillColor: Colors.grey.shade50,
                              hintText:
                                  'Chọn loại thiết bị (Nồi cơm, Lò vi sóng...)',
                              hintStyle: const TextStyle(
                                fontSize: 13,
                                color: AppColors.textMuted,
                              ),
                            ),
                            initialValue: items.any((i) => i.id == state.itemId)
                                ? state.itemId
                                : null,
                            items: items.map((item) {
                              return DropdownMenuItem<String>(
                                value: item.id,
                                child: Text(
                                  item.name,
                                  style: const TextStyle(fontSize: 13),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              );
                            }).toList(),
                            onChanged: (val) {
                              if (val != null) {
                                final matchedItem = items
                                    .where((it) => it.id == val)
                                    .firstOrNull;
                                ref
                                    .read(createListingNotifierProvider.notifier)
                                    .updateBasicSpecs(
                                      itemId: val,
                                      itemInspectionSupported:
                                          matchedItem?.inspectionSupported ??
                                          true,
                                      itemMandatoryHighValueInspection:
                                          matchedItem
                                              ?.mandatoryHighValueInspection ??
                                          true,
                                    );
                              }
                            },
                          ),
                        ],
                      );
                    },
                    loading: () => const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8.0),
                      child: LinearProgressIndicator(),
                    ),
                    error: (err, stack) => Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Không thể tải danh sách loại thiết bị.',
                            style: TextStyle(
                              color: AppColors.error,
                              fontSize: 12,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () => ref.invalidate(
                            itemsByCategoryProvider(selectedCategoryId),
                          ),
                          child: const Text('Thử lại'),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Brand & Model Card
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(
                      Icons.branding_watermark_outlined,
                      size: 18,
                      color: AppColors.primary,
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Thương Hiệu & Dòng Máy *',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Thương hiệu *',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextField(
                            controller: _brandController,
                            maxLength: 120,
                            onChanged: (value) => ref
                                .read(createListingNotifierProvider.notifier)
                                .updateBasicSpecs(brand: value),
                            decoration: const InputDecoration(
                              hintText: 'VD: Panasonic, Sunhouse',
                              counterText: '',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            state.postId != null
                                ? 'Giá bán (VNĐ) *'
                                : 'Giá lúc mua (VNĐ)',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          TextField(
                            controller: _purchasePriceController,
                            keyboardType: TextInputType.number,
                            inputFormatters: [_VietnameseDongFormatter()],
                            onChanged: _onPurchasePriceChanged,
                            decoration: const InputDecoration(
                              hintText: 'VD: 5.000.000',
                              suffixText: 'đ',
                              border: OutlineInputBorder(),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: _popularBrands.take(6).map((b) {
                    return ActionChip(
                      label: Text(b, style: const TextStyle(fontSize: 10)),
                      backgroundColor: AppColors.surface,
                      side: const BorderSide(color: AppColors.border),
                      onPressed: () {
                        _brandController.text = b;
                        ref
                            .read(createListingNotifierProvider.notifier)
                            .updateBasicSpecs(brand: b);
                      },
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Shipping Package Card (Lalamove)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(
                      Icons.local_shipping_outlined,
                      size: 18,
                      color: AppColors.primary,
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Thông Số Đóng Gói Kiện Hàng (Bắt buộc) *',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                const Text(
                  'Hệ thống tự động liên kết cước phí vận chuyển Lalamove dựa trên trọng lượng và kích thước kiện hàng này.',
                  style: TextStyle(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Chọn Nhanh Gói Chuẩn:',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: _packagePresets.map((p) {
                    return ActionChip(
                      label: Text(
                        p['name'] as String,
                        style: const TextStyle(fontSize: 10),
                      ),
                      backgroundColor: AppColors.surface,
                      side: const BorderSide(color: AppColors.border),
                      onPressed: () => _applyPreset(p),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Row(
                        children: [
                          const Flexible(
                            child: Text(
                              'Đơn vị khối lượng',
                              style: TextStyle(fontSize: 11),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 4),
                          _unitPicker(
                            value: _weightUnit,
                            units: const ['g', 'kg'],
                            onChanged: _changeWeightUnit,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Row(
                        children: [
                          const Flexible(
                            child: Text(
                              'Đơn vị kích thước',
                              style: TextStyle(fontSize: 11),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 4),
                          _unitPicker(
                            value: _dimensionUnit,
                            units: const ['cm', 'm'],
                            onChanged: _changeDimensionUnit,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: SlTextField(
                        label: 'Trọng lượng ($_weightUnit) *',
                        hint: _weightUnit == 'kg' ? 'VD: 3.5' : 'VD: 3500',
                        controller: _weightController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        onChanged: (_) => _syncPackage(),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SlTextField(
                        label: 'Chiều dài ($_dimensionUnit) *',
                        hint: _dimensionUnit == 'm' ? 'VD: 0.35' : 'VD: 35',
                        controller: _lengthController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        onChanged: (_) => _syncPackage(),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: SlTextField(
                        label: 'Chiều rộng ($_dimensionUnit) *',
                        hint: _dimensionUnit == 'm' ? 'VD: 0.25' : 'VD: 25',
                        controller: _widthController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        onChanged: (_) => _syncPackage(),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SlTextField(
                        label: 'Chiều cao ($_dimensionUnit) *',
                        hint: _dimensionUnit == 'm' ? 'VD: 0.20' : 'VD: 20',
                        controller: _heightController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        onChanged: (_) => _syncPackage(),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const Text(
                  'Hàng có tháo rời khi vận chuyển được không?',
                  style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    ChoiceChip(
                      label: const Text(
                        'Không (Nguyên khối)',
                        style: TextStyle(fontSize: 11),
                      ),
                      selected: !state.canDisassemble,
                      onSelected: (_) => ref
                          .read(createListingNotifierProvider.notifier)
                          .setCanDisassemble(false),
                    ),
                    ChoiceChip(
                      label: const Text(
                        'Có (Tháo rời được)',
                        style: TextStyle(fontSize: 11),
                      ),
                      selected: state.canDisassemble,
                      onSelected: (_) => ref
                          .read(createListingNotifierProvider.notifier)
                          .setCanDisassemble(true),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                // Dynamic Lalamove Vehicle validation warning (hide green banner when valid)
                Builder(
                  builder: (_) {
                    final catalog = state.vehicleCatalog;
                    final pkg = state.shippingPackage;
                    final invalidDims = !state.hasValidShippingDimensions;
                    final noVehicleFits =
                        !invalidDims &&
                        catalog != null &&
                        catalog.vehicles.isNotEmpty &&
                        state.fittingVehicles.isEmpty;
                    final hasCatalogError = state.vehicleCatalogError != null;
                    if (!invalidDims && !noVehicleFits && !hasCatalogError) {
                      return const SizedBox.shrink();
                    }
                    final isError = invalidDims || noVehicleFits;
                    final badgeColor = isError
                        ? AppColors.error
                        : AppColors.warning;
                    final badgeBg = isError
                        ? AppColors.errorLight
                        : AppColors.warningLight;
                    final message = state.isLengthLessThanWidth
                        ? 'Chiều dài phải lớn hơn hoặc bằng chiều rộng (Dài ≥ Rộng).'
                        : invalidDims
                        ? 'Vui lòng nhập đầy đủ khối lượng (≥ 1g) và Dài/Rộng/Cao (≥ ${catalog?.minDimensionCm ?? 1} cm).'
                        : noVehicleFits
                        ? 'Kiện hàng (${(pkg.weightGrams / 1000).toStringAsFixed(1)} kg, ${pkg.lengthCm}×${pkg.widthCm}×${pkg.heightCm} cm) vượt giới hạn các phương tiện Lalamove hỗ trợ.'
                        : 'Không thể tải danh sách phương tiện Lalamove.';
                    return Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: badgeBg,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: badgeColor.withValues(alpha: 0.35),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.warning_amber_rounded,
                            size: 20,
                            color: badgeColor,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              message,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: badgeColor,
                              ),
                            ),
                          ),
                          if (hasCatalogError)
                            TextButton(
                              onPressed: () => ref
                                  .read(createListingNotifierProvider.notifier)
                                  .loadShippingVehicleCatalog(),
                              child: const Text(
                                'Tải lại xe',
                                style: TextStyle(fontSize: 11),
                              ),
                            ),
                        ],
                      ),
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Purchase Time Card
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(
                      Icons.calendar_today_outlined,
                      size: 18,
                      color: AppColors.primary,
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Thời Điểm Mua Sản Phẩm *',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: _choosePurchaseDate,
                  icon: const Icon(Icons.calendar_month_outlined),
                  label: Text(_purchaseDateLabel),
                ),
                const SizedBox(height: 8),
                const Text(
                  'Gợi ý nhanh tính từ hôm nay',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children:
                      [
                        (
                          'Hôm qua',
                          DateTime.now().subtract(const Duration(days: 1)),
                        ),
                        ('1 tháng trước', _monthsAgo(DateTime.now(), 1)),
                        ('3 tháng trước', _monthsAgo(DateTime.now(), 3)),
                        ('6 tháng trước', _monthsAgo(DateTime.now(), 6)),
                        (
                          '1 năm trước',
                          DateTime.now().subtract(const Duration(days: 365)),
                        ),
                        (
                          '2 năm trước',
                          DateTime.now().subtract(const Duration(days: 730)),
                        ),
                        (
                          '3 năm trước',
                          DateTime.now().subtract(const Duration(days: 1095)),
                        ),
                        ('Đầu năm nay', DateTime(DateTime.now().year, 1, 1)),
                      ].map((suggestion) {
                        return ActionChip(
                          label: Text(
                            suggestion.$1,
                            style: const TextStyle(fontSize: 10),
                          ),
                          backgroundColor: AppColors.surface,
                          side: const BorderSide(color: AppColors.border),
                          onPressed: () => _setPurchaseDate(suggestion.$2),
                        );
                      }).toList(),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Photos Header
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              const Text(
                'Hình Ảnh Thiết Bị Thực Tế *',
                softWrap: true,
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: AppColors.textPrimary,
                ),
              ),
              Text(
                isExistingDraft
                    ? '$totalPhotoCount/6 ảnh'
                    : '${photos.length}/6 ảnh (Tối thiểu 3)',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: canContinue
                      ? AppColors.success
                      : AppColors.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),

          if (!isExistingDraft && totalPhotoCount < 6)
            Align(
              alignment: Alignment.centerLeft,
              child: OutlinedButton.icon(
                onPressed: _pickMultipleImages,
                icon: const Icon(Icons.collections_outlined),
                label: Text('Chọn nhiều ảnh ($totalPhotoCount/6)'),
              ),
            ),
          if (!isExistingDraft && totalPhotoCount < 6) const SizedBox(height: 8),

          if (isExistingDraft)
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.infoLight,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: AppColors.info.withValues(alpha: 0.35),
                ),
              ),
              child: const Row(
                children: [
                  Icon(Icons.info_outline, size: 18, color: AppColors.info),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Bộ ảnh của bản nháp đã được lưu trên hệ thống khi khởi tạo và sẽ giữ nguyên khi bạn tiếp tục chỉnh sửa nội dung.',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ],
              ),
            )
          else
          // Photo Grid (6 slots)
          ResponsiveGrid(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            minTileWidth: 150,
            maxColumns: 2,
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 0.95,
            itemCount: 6,
            itemBuilder: (context, index) {
              final hasImage = index < photos.length;

              return InkWell(
                borderRadius: BorderRadius.circular(14),
                onTap: () {
                  if (!hasImage && totalPhotoCount >= 6) {
                    _showPhotoLimitMessage();
                    return;
                  }
                  _showImageSourceDialog(index);
                },
                child: Container(
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: hasImage ? AppColors.primary : AppColors.border,
                      width: hasImage ? 1.5 : 1.0,
                    ),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(13),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (hasImage)
                          Image.file(photos[index], fit: BoxFit.cover)
                        else
                          Center(
                            child: Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: AppColors.divider,
                                shape: BoxShape.circle,
                              ),
                              child: const Icon(
                                Icons.add_a_photo_outlined,
                                color: AppColors.textSecondary,
                                size: 22,
                              ),
                            ),
                          ),

                        if (hasImage && index == 0)
                          Positioned(
                            left: 6,
                            bottom: 6,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 7,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.primary.withValues(alpha: 0.9),
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: const Text(
                                'Ảnh bìa',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),

                        // Delete button overlay
                        if (hasImage)
                          Positioned(
                            top: 6,
                            right: 6,
                            child: GestureDetector(
                              onTap: () => _removePhoto(index),
                              child: Container(
                                padding: const EdgeInsets.all(4),
                                decoration: const BoxDecoration(
                                  color: Colors.black54,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.close,
                                  color: Colors.white,
                                  size: 16,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 24),

          // Error message
          if (state.errorMessage != null) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.errorLight,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                state.errorMessage!,
                style: const TextStyle(
                  color: AppColors.error,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],

          // AI Processing notice
          if (state.isLoading) ...[
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: AppColors.primaryLight.withValues(alpha: 0.5),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: AppColors.primary.withValues(alpha: 0.3),
                ),
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.primary,
                    ),
                  ),
                  SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      isExistingDraft
                          ? 'Đang mở lại bản nháp sản phẩm...'
                          : 'Đang tải ảnh và khởi tạo bản nháp sản phẩm... Quá trình có thể mất 15-30 giây.',
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.primaryHover,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
          ],

          // Submit Step 1 Buttons (Web FE parity: AI mode vs Manual 0-credit mode)
          SlButton(
            text: isExistingDraft
                ? 'Tiếp Tục: Hoàn Thiện Bản Nháp Với AI'
                : 'Tiếp Tục: Phân Tích Với AI (${photos.length}/6 ảnh)',
            icon: const Icon(Icons.auto_awesome, color: Colors.white, size: 20),
            isLoading: state.isLoading,
            onPressed: canContinue
                ? () {
                    if (!_validateStep1BeforeInit(
                      isExistingDraft: isExistingDraft,
                    )) {
                      return;
                    }
                    final creditState = ref.read(creditNotifierProvider);
                    if (!isExistingDraft &&
                        creditState.balance.chatCredits < 1) {
                      _showNoCreditsDialog();
                      return;
                    }
                    _showAiScanConfirmModal();
                  }
                : null,
          ),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.textPrimary,
              side: const BorderSide(color: AppColors.border),
              padding: const EdgeInsets.symmetric(vertical: 13, horizontal: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            icon: const Icon(Icons.edit_note_rounded, size: 20),
            label: Text(
              isExistingDraft
                  ? 'Tiếp Tục Tự Chỉnh Sửa Bản Nháp (0 Credit)'
                  : 'Tự Đăng Bài Không Dùng AI (0 Credit)',
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold),
            ),
            onPressed: (canContinue && !state.isLoading)
                ? _startManualInit
                : null,
          ),
        ],
      ),
    );
  }
}

class _VietnameseDongFormatter extends TextInputFormatter {
  final NumberFormat _numberFormat = NumberFormat.decimalPattern('vi_VN');

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) {
      return const TextEditingValue(
        text: '',
        selection: TextSelection.collapsed(offset: 0),
      );
    }
    final amount = int.tryParse(digits);
    if (amount == null) return oldValue;

    final cursor = newValue.selection.extentOffset
        .clamp(0, newValue.text.length)
        .toInt();
    final digitsBeforeCursor = newValue.text
        .substring(0, cursor)
        .replaceAll(RegExp(r'[^0-9]'), '');
    final formatted = _numberFormat.format(amount);
    final formattedCursor = digitsBeforeCursor.isEmpty
        ? 0
        : _numberFormat.format(int.parse(digitsBeforeCursor)).length;
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formattedCursor),
      composing: TextRange.empty,
    );
  }
}
