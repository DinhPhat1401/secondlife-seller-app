import 'dart:io';
import 'package:secondlife_app_seller/core/network/error_handler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:secondlife_app_seller/features/auth/presentation/auth_providers.dart';
import 'package:secondlife_app_seller/features/credits/presentation/credit_providers.dart';
import '../data/post_repository.dart';
import '../domain/post_models.dart';
import 'seller_listings_providers.dart';

final postRepositoryProvider = Provider<PostRepository>((ref) {
  final client = ref.watch(apiClientProvider);
  return PostRepository(client: client);
});

class CreateListingState {
  final int step; // 0 to 4
  final bool isLoading;
  final String? errorMessage;
  final bool needsValuationDetails;
  final String? postId;
  final String? aiSessionId;
  final String initMode; // 'ai' | 'manual'
  final bool isInitialDraft;
  final List<File> photos;
  final List<String> existingPhotoUrls;
  final List<String> suggestedQuestions;
  final List<AiChatMessageModel> chatMessages;
  final String description;
  final String? categoryId;
  final String? itemId;
  final String brand;
  final String model;
  final double purchasePriceVnd;
  final int purchaseYear;
  final String purchaseTimeNote;
  final ApplianceCondition condition;
  final String title;
  final AiPriceEstimationModel? priceEstimation;
  final List<AiPriceEstimationModel> valuationHistory;
  final bool isLoadingValuationHistory;
  final double userPriceVnd;
  final ShippingPackageModel shippingPackage;
  final String packageWeightUnit;
  final String packageDimensionUnit;
  final bool canDisassemble;
  final ShippingVehicleCatalogModel? vehicleCatalog;
  final bool vehicleCatalogLoading;
  final String? vehicleCatalogError;
  final bool descriptionAccepted;
  final bool isSubmitted;
  final double highValueThreshold;
  final bool highValuePolicyLoaded;
  final bool highValuePolicyLoadFailed;
  final bool itemInspectionSupported;
  final bool itemMandatoryHighValueInspection;
  final PostSubmitResponseModel? submitResponse;

  const CreateListingState({
    this.step = 0,
    this.isLoading = false,
    this.errorMessage,
    this.needsValuationDetails = false,
    this.postId,
    this.aiSessionId,
    this.initMode = 'ai',
    this.isInitialDraft = false,
    this.photos = const [],
    this.existingPhotoUrls = const [],
    this.suggestedQuestions = const [],
    this.chatMessages = const [],
    this.description = '',
    this.categoryId,
    this.itemId,
    this.brand = '',
    this.model = '',
    this.purchasePriceVnd = 0.0,
    this.purchaseYear = 2024,
    this.purchaseTimeNote = '',
    this.condition = ApplianceCondition.usedGood,
    this.title = '',
    this.priceEstimation,
    this.valuationHistory = const [],
    this.isLoadingValuationHistory = false,
    this.userPriceVnd = 0.0,
    this.shippingPackage = const ShippingPackageModel(),
    this.packageWeightUnit = 'g',
    this.packageDimensionUnit = 'cm',
    this.canDisassemble = false,
    this.vehicleCatalog,
    this.vehicleCatalogLoading = false,
    this.vehicleCatalogError,
    this.descriptionAccepted = false,
    this.isSubmitted = false,
    this.highValueThreshold = 0.0,
    this.highValuePolicyLoaded = false,
    this.highValuePolicyLoadFailed = false,
    this.itemInspectionSupported = true,
    this.itemMandatoryHighValueInspection = true,
    this.submitResponse,
  });

  CreateListingState copyWith({
    int? step,
    bool? isLoading,
    String? errorMessage,
    bool? needsValuationDetails,
    String? postId,
    String? aiSessionId,
    String? initMode,
    bool? isInitialDraft,
    List<File>? photos,
    List<String>? existingPhotoUrls,
    List<String>? suggestedQuestions,
    List<AiChatMessageModel>? chatMessages,
    String? description,
    String? categoryId,
    String? itemId,
    String? brand,
    String? model,
    double? purchasePriceVnd,
    int? purchaseYear,
    String? purchaseTimeNote,
    ApplianceCondition? condition,
    String? title,
    AiPriceEstimationModel? priceEstimation,
    List<AiPriceEstimationModel>? valuationHistory,
    bool? isLoadingValuationHistory,
    double? userPriceVnd,
    ShippingPackageModel? shippingPackage,
    String? packageWeightUnit,
    String? packageDimensionUnit,
    bool? canDisassemble,
    ShippingVehicleCatalogModel? vehicleCatalog,
    bool? vehicleCatalogLoading,
    String? vehicleCatalogError,
    bool clearVehicleCatalogError = false,
    bool? descriptionAccepted,
    bool? isSubmitted,
    double? highValueThreshold,
    bool? highValuePolicyLoaded,
    bool? highValuePolicyLoadFailed,
    bool? itemInspectionSupported,
    bool? itemMandatoryHighValueInspection,
    PostSubmitResponseModel? submitResponse,
    bool clearSubmitResponse = false,
  }) {
    return CreateListingState(
      step: step ?? this.step,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage,
      needsValuationDetails: needsValuationDetails ?? this.needsValuationDetails,
      postId: postId ?? this.postId,
      aiSessionId: aiSessionId ?? this.aiSessionId,
      initMode: initMode ?? this.initMode,
      isInitialDraft: isInitialDraft ?? this.isInitialDraft,
      photos: photos ?? this.photos,
      existingPhotoUrls: existingPhotoUrls ?? this.existingPhotoUrls,
      suggestedQuestions: suggestedQuestions ?? this.suggestedQuestions,
      chatMessages: chatMessages ?? this.chatMessages,
      description: description ?? this.description,
      categoryId: categoryId ?? this.categoryId,
      itemId: itemId ?? this.itemId,
      brand: brand ?? this.brand,
      model: model ?? this.model,
      purchasePriceVnd: purchasePriceVnd ?? this.purchasePriceVnd,
      purchaseYear: purchaseYear ?? this.purchaseYear,
      purchaseTimeNote: purchaseTimeNote ?? this.purchaseTimeNote,
      condition: condition ?? this.condition,
      title: title ?? this.title,
      priceEstimation: needsValuationDetails == true ? null : priceEstimation ?? this.priceEstimation,
      valuationHistory: valuationHistory ?? this.valuationHistory,
      isLoadingValuationHistory:
          isLoadingValuationHistory ?? this.isLoadingValuationHistory,
      userPriceVnd: userPriceVnd ?? this.userPriceVnd,
      shippingPackage: shippingPackage ?? this.shippingPackage,
      packageWeightUnit: packageWeightUnit ?? this.packageWeightUnit,
      packageDimensionUnit: packageDimensionUnit ?? this.packageDimensionUnit,
      canDisassemble: canDisassemble ?? this.canDisassemble,
      vehicleCatalog: vehicleCatalog ?? this.vehicleCatalog,
      vehicleCatalogLoading:
          vehicleCatalogLoading ?? this.vehicleCatalogLoading,
      vehicleCatalogError: clearVehicleCatalogError
          ? null
          : (vehicleCatalogError ?? this.vehicleCatalogError),
      descriptionAccepted: descriptionAccepted ?? this.descriptionAccepted,
      isSubmitted: isSubmitted ?? this.isSubmitted,
      highValueThreshold: highValueThreshold ?? this.highValueThreshold,
      highValuePolicyLoaded:
          highValuePolicyLoaded ?? this.highValuePolicyLoaded,
      highValuePolicyLoadFailed:
          highValuePolicyLoadFailed ?? this.highValuePolicyLoadFailed,
      itemInspectionSupported:
          itemInspectionSupported ?? this.itemInspectionSupported,
      itemMandatoryHighValueInspection:
          itemMandatoryHighValueInspection ??
          this.itemMandatoryHighValueInspection,
      submitResponse: clearSubmitResponse
          ? null
          : (submitResponse ?? this.submitResponse),
    );
  }

  static const double minSellingPriceVnd = 1000.0;
  static const double maxSellingPriceVnd = 1000000000.0;

  bool get isHighValueListing =>
      highValuePolicyLoaded &&
      itemInspectionSupported &&
      itemMandatoryHighValueInspection &&
      userPriceVnd > highValueThreshold;

  bool get isLengthLessThanWidth =>
      shippingPackage.lengthCm > 0 &&
      shippingPackage.widthCm > 0 &&
      shippingPackage.lengthCm < shippingPackage.widthCm;

  bool get hasValidShippingDimensions =>
      shippingPackage.weightGrams >= 1 &&
      shippingPackage.lengthCm >= (vehicleCatalog?.minDimensionCm ?? 1) &&
      shippingPackage.widthCm >= (vehicleCatalog?.minDimensionCm ?? 1) &&
      shippingPackage.heightCm >= (vehicleCatalog?.minDimensionCm ?? 1) &&
      !isLengthLessThanWidth;

  List<ShippingVehicleLimitModel> get fittingVehicles =>
      vehicleCatalog?.fittingVehicles(shippingPackage) ?? const [];

  ShippingVehicleLimitModel? get suggestedVehicle =>
      vehicleCatalog?.suggestVehicle(shippingPackage);

  bool get isPriceInAllowedRange =>
      userPriceVnd >= minSellingPriceVnd && userPriceVnd <= maxSellingPriceVnd;

  bool get hasUnsavedProgress =>
      !isSubmitted &&
      (postId != null ||
          step > 0 ||
          photos.isNotEmpty ||
          brand.trim().isNotEmpty ||
          title.trim().isNotEmpty ||
          description.trim().isNotEmpty);
}

class CreateListingNotifier extends Notifier<CreateListingState> {
  @override
  CreateListingState build() {
    Future.microtask(loadHighValuePolicy);
    Future.microtask(loadShippingVehicleCatalog);
    return CreateListingState(purchaseYear: DateTime.now().year);
  }

  PostRepository get _repo => ref.read(postRepositoryProvider);

  Future<void> loadShippingVehicleCatalog({
    double? latitude,
    double? longitude,
  }) async {
    state = state.copyWith(
      vehicleCatalogLoading: true,
      clearVehicleCatalogError: true,
    );
    try {
      var resolvedLat = latitude;
      var resolvedLng = longitude;
      if (resolvedLat == null || resolvedLng == null) {
        final coords = await _repo.getPickupAddressCoordinates();
        resolvedLat ??= coords?.latitude;
        resolvedLng ??= coords?.longitude;
      }
      final catalog = await _repo.getShippingVehicles(
        latitude: resolvedLat,
        longitude: resolvedLng,
      );
      if (!ref.mounted) return;
      state = state.copyWith(
        vehicleCatalog: catalog,
        vehicleCatalogLoading: false,
        clearVehicleCatalogError: true,
      );
    } catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(
        vehicleCatalogLoading: false,
        vehicleCatalogError: e.toString(),
      );
    }
  }

  Future<void> loadHighValuePolicy() async {
    state = state.copyWith(highValuePolicyLoadFailed: false);
    try {
      final policy = await _repo.getHighValuePolicy();
      if (policy.thresholdPrice < 0) {
        throw const FormatException('Ngưỡng kiểm định không hợp lệ.');
      }
      state = state.copyWith(
        highValueThreshold: policy.thresholdPrice,
        highValuePolicyLoaded: true,
        highValuePolicyLoadFailed: false,
      );
    } catch (_) {
      state = state.copyWith(highValuePolicyLoadFailed: true);
    }
  }

  void prepareExistingDraftForSubmission({
    required String postId,
    required String title,
    required String description,
    required String itemCondition,
    required double price,
    required ShippingPackageModel shippingPackage,
    required List<String> imageUrls,
    String? categoryId,
    String? itemId,
    String? brand,
    String? model,
    double? purchasePriceVnd,
    int? purchaseYear,
    String? purchaseTimeNote,
    bool descriptionAccepted = false,
  }) {
    final extractedOrigPrice = extractOriginalPriceFromDescription(description);
    final cleanDesc = stripOriginalPriceTag(description);
    state = CreateListingState(
      // FE resumes an existing draft at Step 2 (index 1). Keep the existing
      // post and images so reopening never creates or scans a second post.
      step: 1,
      postId: postId,
      isInitialDraft: true,
      title: title,
      description: cleanDesc,
      condition: ApplianceCondition.fromCode(itemCondition),
      userPriceVnd: price,
      shippingPackage: shippingPackage,
      existingPhotoUrls: imageUrls,
      categoryId: categoryId,
      itemId: itemId,
      brand: brand ?? '',
      model: model ?? '',
      purchasePriceVnd: (purchasePriceVnd != null && purchasePriceVnd > 0)
          ? purchasePriceVnd
          : extractedOrigPrice,
      purchaseYear: purchaseYear ?? DateTime.now().year,
      purchaseTimeNote: purchaseTimeNote ?? '',
      descriptionAccepted: descriptionAccepted,
      highValueThreshold: state.highValueThreshold,
      highValuePolicyLoaded: state.highValuePolicyLoaded,
      highValuePolicyLoadFailed: state.highValuePolicyLoadFailed,
      vehicleCatalog: state.vehicleCatalog,
      vehicleCatalogLoading: state.vehicleCatalogLoading,
      vehicleCatalogError: state.vehicleCatalogError,
    );
    if (!state.highValuePolicyLoaded) {
      Future.microtask(loadHighValuePolicy);
    }
    if (state.vehicleCatalog == null && !state.vehicleCatalogLoading) {
      Future.microtask(loadShippingVehicleCatalog);
    }
  }

  void goToStep(int step) {
    if (step >= 0 && step <= 4) {
      state = state.copyWith(step: step, errorMessage: null);
    }
  }

  String _descriptionForBackend() {
    return attachOriginalPriceTag(state.description, state.purchasePriceVnd);
  }

  Future<bool> saveDraft({bool throwOnError = false}) async {
    if (state.postId == null) return false;
    try {
      final descriptionPayload = _descriptionForBackend();
      final draftData = <String, dynamic>{
        'title': state.title.trim(),
        'description': descriptionPayload,
        'itemCondition': state.condition.code,
        if (state.userPriceVnd > 0) 'price': state.userPriceVnd,
        if (state.shippingPackage.weightGrams > 0)
          'shippingWeight': state.shippingPackage.weightGrams,
        if (state.shippingPackage.lengthCm > 0)
          'shippingLength': state.shippingPackage.lengthCm,
        if (state.shippingPackage.widthCm > 0)
          'shippingWidth': state.shippingPackage.widthCm,
        if (state.shippingPackage.heightCm > 0)
          'shippingHeight': state.shippingPackage.heightCm,
      };
      await _repo.updateDraft(postId: state.postId!, data: draftData);
      return true;
    } catch (e) {
      if (throwOnError) rethrow;
      state = state.copyWith(errorMessage: e.toString());
      return false;
    }
  }

  // Save Step 2 (Description + Package) and advance to Step 3 (Accept Description)
  Future<bool> saveAndProceedToAccept() async {
    final trimmedTitle = state.title.trim();
    final trimmedDesc = stripOriginalPriceTag(state.description).trim();
    if (trimmedTitle.isEmpty) {
      state = state.copyWith(errorMessage: 'Vui lòng nhập tiêu đề bài đăng');
      return false;
    }
    if (trimmedTitle.length > 255) {
      state = state.copyWith(
        errorMessage: 'Tiêu đề bài đăng không được vượt quá 255 ký tự',
      );
      return false;
    }
    if (trimmedDesc.length < 10) {
      state = state.copyWith(
        errorMessage:
            'Vui lòng nhập mô tả sản phẩm (tối thiểu 10 ký tự) hoặc hoàn thiện cùng AI',
      );
      return false;
    }
    if (trimmedDesc.length > 10000) {
      state = state.copyWith(
        errorMessage: 'Nội dung mô tả không được vượt quá 10.000 ký tự',
      );
      return false;
    }
    final minDim = state.vehicleCatalog?.minDimensionCm ?? 1;
    if (state.shippingPackage.weightGrams < 1) {
      state = state.copyWith(
        errorMessage: 'Vui lòng nhập trọng lượng kiện hàng (≥ 1g)',
      );
      return false;
    }
    if (state.shippingPackage.lengthCm < minDim ||
        state.shippingPackage.widthCm < minDim ||
        state.shippingPackage.heightCm < minDim) {
      state = state.copyWith(
        errorMessage:
            'Vui lòng nhập đủ Dài, Rộng, Cao kiện hàng (tối thiểu $minDim cm)',
      );
      return false;
    }
    if (state.isLengthLessThanWidth) {
      state = state.copyWith(
        errorMessage:
            'Chiều dài phải lớn hơn hoặc bằng chiều rộng (Dài ≥ Rộng)',
      );
      return false;
    }
    if (state.vehicleCatalog != null &&
        state.vehicleCatalog!.vehicles.isNotEmpty &&
        state.fittingVehicles.isEmpty) {
      state = state.copyWith(
        errorMessage:
            'Kích thước/trọng lượng kiện hàng vượt quá giới hạn phương tiện Lalamove hỗ trợ. Vui lòng kiểm tra lại.',
      );
      return false;
    }

    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      await saveDraft(throwOnError: true);
      state = state.copyWith(isLoading: false, step: 2);
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
      return false;
    }
  }

  // Step 3: Accept Description snapshot (POST /accept-description)
  Future<bool> acceptDescription({bool skipValuation = false}) async {
    if (state.postId == null) return false;
    final trimmedTitle = state.title.trim();
    final trimmedDesc = stripOriginalPriceTag(state.description).trim();
    if (trimmedTitle.isEmpty || trimmedTitle.length > 255) {
      state = state.copyWith(
        errorMessage: 'Tiêu đề bài đăng phải từ 1 đến 255 ký tự.',
      );
      return false;
    }
    if (trimmedDesc.length < 10 || trimmedDesc.length > 10000) {
      state = state.copyWith(
        errorMessage: 'Mô tả sản phẩm phải từ 10 đến 10.000 ký tự.',
      );
      return false;
    }
    if (skipValuation && !state.isPriceInAllowedRange) {
      state = state.copyWith(
        errorMessage: state.userPriceVnd < CreateListingState.minSellingPriceVnd
            ? 'Vui lòng nhập giá bán tối thiểu 1.000đ.'
            : 'Giá bán không được vượt quá 1.000.000.000đ (1 tỷ VNĐ).',
      );
      return false;
    }

    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      await saveDraft(throwOnError: true);
      final descriptionPayload = _descriptionForBackend();
      await _repo.acceptDescription(
        postId: state.postId!,
        description: descriptionPayload,
      );
      state = state.copyWith(
        isLoading: false,
        descriptionAccepted: true,
        step: skipValuation
            ? 4
            : 3, // Step 4 (Định giá AI) hoặc Bước 5 (Đăng bài)
      );
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
      return false;
    }
  }

  void setPhotos(List<File> photos) {
    state = state.copyWith(photos: photos);
  }

  void updateBasicSpecs({
    String? categoryId,
    String? itemId,
    String? brand,
    String? model,
    int? purchaseYear,
    ApplianceCondition? condition,
    bool? itemInspectionSupported,
    bool? itemMandatoryHighValueInspection,
  }) {
    state = state.copyWith(
      categoryId: categoryId ?? state.categoryId,
      itemId: itemId ?? state.itemId,
      brand: brand ?? state.brand,
      model: model ?? state.model,
      purchaseYear: purchaseYear ?? state.purchaseYear,
      condition: condition ?? state.condition,
      itemInspectionSupported:
          itemInspectionSupported ?? state.itemInspectionSupported,
      itemMandatoryHighValueInspection:
          itemMandatoryHighValueInspection ??
          state.itemMandatoryHighValueInspection,
    );
  }

  void setPurchaseTimeNote(String note) {
    state = state.copyWith(purchaseTimeNote: note);
  }

  void setPurchaseYear(int year) {
    state = state.copyWith(purchaseYear: year);
  }

  void setTitle(String title) {
    state = state.copyWith(title: title);
  }

  void setDescription(String desc) {
    state = state.copyWith(description: desc, descriptionAccepted: false);
  }

  void setUserPrice(double price) {
    state = state.copyWith(userPriceVnd: price);
  }

  void setPurchasePrice(double price) {
    state = state.copyWith(purchasePriceVnd: price);
  }

  void setShippingPackage(ShippingPackageModel pkg) {
    state = state.copyWith(shippingPackage: pkg);
  }

  void setCanDisassemble(bool value) {
    state = state.copyWith(canDisassemble: value);
  }

  void setPackageUnits({String? weightUnit, String? dimensionUnit}) {
    state = state.copyWith(
      packageWeightUnit: weightUnit,
      packageDimensionUnit: dimensionUnit,
    );
  }

  void clearSubmitResultForEdit({int? targetStep}) {
    state = state.copyWith(
      isSubmitted: false,
      clearSubmitResponse: true,
      errorMessage: null,
      step: targetStep ?? state.step,
    );
  }

  Future<void> abandonAndDeleteNewDraft() async {
    final postIdToDelete = !state.isInitialDraft ? state.postId : null;
    if (postIdToDelete != null && postIdToDelete.isNotEmpty) {
      try {
        await _repo.deleteDraft(postIdToDelete);
      } catch (_) {}
    }
    reset();
  }

  // Step 1: Upload photos & Init Post (mode: 'ai' or 'manual')
  Future<bool> initPost({String mode = 'ai'}) async {
    final isExistingDraft = state.postId != null;
    final normalizedMode = mode.toLowerCase() == 'manual' ? 'manual' : 'ai';

    if (!isExistingDraft && (state.photos.length < 3 || state.photos.length > 6)) {
      state = state.copyWith(
        errorMessage: 'Vui lòng chọn từ 3 đến 6 ảnh thiết bị thực tế',
      );
      return false;
    }
    if (isExistingDraft &&
        state.existingPhotoUrls.isEmpty &&
        state.photos.length < 3) {
      state = state.copyWith(
        errorMessage: 'Vui lòng giữ ít nhất một ảnh sản phẩm trong bản nháp.',
      );
      return false;
    }
    if (state.categoryId == null || state.categoryId!.isEmpty) {
      state = state.copyWith(
        errorMessage: 'Vui lòng chọn Danh Mục Thiết Bị trước khi tiếp tục',
      );
      return false;
    }
    if (!isExistingDraft) {
      final parsedDate = DateTime.tryParse(state.purchaseTimeNote);
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      if (parsedDate == null) {
        state = state.copyWith(
          errorMessage: 'Vui lòng chọn ngày, tháng, năm mua sản phẩm',
        );
        return false;
      }
      final pickedDay = DateTime(parsedDate.year, parsedDate.month, parsedDate.day);
      if (!pickedDay.isBefore(today)) {
        state = state.copyWith(
          errorMessage: 'Ngày mua sản phẩm phải là ngày trong quá khứ (trước hôm nay).',
        );
        return false;
      }
      if (pickedDay.year < 1990) {
        state = state.copyWith(
          errorMessage: 'Thời gian mua không hợp lý (tối thiểu từ năm 1990).',
        );
        return false;
      }
      if (state.purchasePriceVnd > 0 &&
          (state.purchasePriceVnd < CreateListingState.minSellingPriceVnd ||
              state.purchasePriceVnd > CreateListingState.maxSellingPriceVnd)) {
        state = state.copyWith(
          errorMessage:
              'Giá lúc mua phải nằm trong khoảng 1.000đ đến 1.000.000.000đ.',
        );
        return false;
      }
      final minDim = state.vehicleCatalog?.minDimensionCm ?? 1;
      if (state.shippingPackage.weightGrams < 1) {
        state = state.copyWith(
          errorMessage: 'Vui lòng nhập trọng lượng kiện hàng (≥ 1g)',
        );
        return false;
      }
      if (state.shippingPackage.lengthCm < minDim ||
          state.shippingPackage.widthCm < minDim ||
          state.shippingPackage.heightCm < minDim) {
        state = state.copyWith(
          errorMessage:
              'Vui lòng nhập đủ Dài, Rộng, Cao kiện hàng (tối thiểu $minDim cm)',
        );
        return false;
      }
      if (state.isLengthLessThanWidth) {
        state = state.copyWith(
          errorMessage:
              'Chiều dài phải lớn hơn hoặc bằng chiều rộng (Dài ≥ Rộng)',
        );
        return false;
      }
      if (state.vehicleCatalog != null &&
          state.vehicleCatalog!.vehicles.isNotEmpty &&
          state.fittingVehicles.isEmpty) {
        state = state.copyWith(
          errorMessage:
              'Kích thước/trọng lượng kiện hàng vượt quá giới hạn phương tiện Lalamove hỗ trợ. Vui lòng kiểm tra lại.',
        );
        return false;
      }
    }

    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      if (isExistingDraft) {
        if (normalizedMode == 'manual' ||
            (state.aiSessionId != null && state.aiSessionId!.isNotEmpty)) {
          state = state.copyWith(
            isLoading: false,
            errorMessage: null,
            initMode: normalizedMode,
            step: 1,
          );
          return true;
        }
        final templateText = await _repo.getDraftQuestionTemplate(
          state.postId!,
        );
        final promptMessage = templateText.trim().isNotEmpty
            ? 'Tôi đang chỉnh sửa bản nháp sản phẩm gia dụng. '
                  'Danh mục: ${state.categoryId}; loại sản phẩm: ${state.itemId}; '
                  'thương hiệu: ${state.brand}; model: ${state.model}; '
                  'tình trạng: ${state.condition.label}. '
                  'Đây là bộ câu hỏi sản phẩm đã được hệ thống chọn: '
                  '$templateText. Hãy dùng các câu hỏi này làm ngữ cảnh cho '
                  'cuộc hội thoại để hoàn thiện mô tả; không tạo lại bộ câu hỏi.'
            : 'Tôi đang chỉnh sửa bản nháp sản phẩm gia dụng. '
                  'Danh mục: ${state.categoryId}; loại sản phẩm: ${state.itemId}; '
                  'thương hiệu: ${state.brand}; model: ${state.model}; '
                  'tình trạng: ${state.condition.label}. '
                  'Hãy hỗ trợ hoàn thiện mô tả sản phẩm từ thông tin bản nháp hiện có.';
        final response = await _repo.sendAiChat(
          postId: state.postId,
          message: promptMessage,
        );
        if (response.sessionId == null || response.sessionId!.isEmpty) {
          throw StateError('Không khởi tạo được phiên trợ lý AI cho bản nháp.');
        }
        final parsed = PostInitResponseModel.fromJson({
          'postId': state.postId,
          'sessionId': response.sessionId,
          'aiInitialMessage': templateText,
        });
        state = state.copyWith(
          isLoading: false,
          initMode: 'ai',
          aiSessionId: response.sessionId,
          suggestedQuestions: parsed.suggestedQuestions,
          chatMessages: const [],
          step: 1,
        );
        return true;
      }

      final res = await _repo.initPost(
        photos: state.photos,
        categoryId: state.categoryId,
        itemId: state.itemId,
        brand: state.brand.trim(),
        mode: normalizedMode,
        shippingWeight: state.shippingPackage.weightGrams,
        shippingLength: state.shippingPackage.lengthCm,
        shippingWidth: state.shippingPackage.widthCm,
        shippingHeight: state.shippingPackage.heightCm,
      );

      final initialMessages = <AiChatMessageModel>[];
      // When the backend returns a question template, render it as interactive
      // survey cards below instead of duplicating the raw markdown in chat.
      if (normalizedMode == 'ai' &&
          res.initialMessage.isNotEmpty &&
          res.suggestedQuestions.isEmpty) {
        initialMessages.add(
          AiChatMessageModel(
            id: 'init-1',
            isUser: false,
            content: res.initialMessage,
            timestamp: DateTime.now(),
          ),
        );
      }

      state = state.copyWith(
        isLoading: false,
        initMode: normalizedMode,
        postId: res.postId,
        aiSessionId: res.aiSessionId.isNotEmpty ? res.aiSessionId : null,
        suggestedQuestions: res.suggestedQuestions,
        chatMessages: initialMessages,
        description: (res.visualReport != null && res.visualReport!.isNotEmpty)
            ? res.visualReport!
            : state.description,
        step: 1, // Advance to Step 2
      );

      if (normalizedMode == 'ai') {
        Future.microtask(() {
          if (!ref.mounted) return;
          ref.read(creditNotifierProvider.notifier).loadInitialData();
        });
      }
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
      return false;
    }
  }

  // Step 2: Chat with AI assistant
  Future<void> sendAiMessage(String text) async {
    if (text.trim().isEmpty || state.aiSessionId == null) return;

    final userMsg = AiChatMessageModel(
      id: 'msg-${DateTime.now().millisecondsSinceEpoch}',
      isUser: true,
      content: text.trim(),
      timestamp: DateTime.now(),
    );

    state = state.copyWith(
      chatMessages: [...state.chatMessages, userMsg],
      isLoading: true,
      errorMessage: null,
    );

    try {
      final response = await _repo.sendAiChat(
        sessionId: state.aiSessionId!,
        message: text.trim(),
      );
      final reply = response.reply;

      final aiMsg = AiChatMessageModel(
        id: 'msg-ai-${DateTime.now().millisecondsSinceEpoch}',
        isUser: false,
        content: reply.isNotEmpty ? reply : 'Đã ghi nhận thông tin của bạn.',
        timestamp: DateTime.now(),
      );

      state = state.copyWith(
        isLoading: false,
        aiSessionId: response.sessionId,
        chatMessages: [...state.chatMessages, aiMsg],
      );
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
    }
  }

  // Finalize AI Chat into complete product description
  Future<bool> finalizeDescription([String? extraNote]) async {
    if (state.aiSessionId == null) {
      state = state.copyWith(errorMessage: 'Không tìm thấy phiên khảo sát AI');
      return false;
    }

    final promptBuffer = StringBuffer();
    if (state.purchaseYear > 0) {
      promptBuffer.write('Năm mua: ${state.purchaseYear}. ');
    }
    if (state.purchaseTimeNote.isNotEmpty) {
      final purchaseDate = DateTime.tryParse(state.purchaseTimeNote);
      if (purchaseDate != null) {
        promptBuffer.write(
          'Ngày mua: ${purchaseDate.day.toString().padLeft(2, '0')}/${purchaseDate.month.toString().padLeft(2, '0')}/${purchaseDate.year}. ',
        );
      } else {
        promptBuffer.write('Thời gian sử dụng: ${state.purchaseTimeNote}. ');
      }
    }
    final pkg = state.shippingPackage;
    if (pkg.weightGrams >= 1) {
      final kgStr = formatParcelFromBaseInteger(pkg.weightGrams, 3);
      promptBuffer.write(
        'Trọng lượng kiện hàng thực tế: $kgStr kg (${pkg.weightGrams} g). ',
      );
    }
    if (pkg.lengthCm >= 1 && pkg.widthCm >= 1 && pkg.heightCm >= 1) {
      promptBuffer.write(
        'Kích thước kiện hàng thực tế (Dài × Rộng × Cao): ${pkg.lengthCm} × ${pkg.widthCm} × ${pkg.heightCm} cm (${state.canDisassemble ? 'có thể tháo rời linh kiện khi đóng gói' : 'nguyên khối'}). ',
      );
    }
    if (extraNote != null && extraNote.isNotEmpty) {
      promptBuffer.write('$extraNote. ');
    }
    promptBuffer.write(
      'Chỉ dùng dữ kiện đã cung cấp, giữ nguyên lỗi và vết trầy đã biết. Nếu đã có trọng lượng và kích thước kiện hàng thực tế, hãy dùng đúng số đo Dài × Rộng × Cao bằng cm đó, tuyệt đối không viết thêm dòng kích thước ước lượng chung chung gây mâu thuẫn. Viết mô tả súc tích, kết câu trọn vẹn, không viết dở dang.',
    );

    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final res = await _repo.finalizeChat(
        sessionId: state.aiSessionId!,
        message: promptBuffer.toString(),
      );

      final finalDesc = res.description.isNotEmpty
          ? res.description
          : state.description;
      state = state.copyWith(
        isLoading: false,
        description: finalDesc,
        descriptionAccepted: false,
        title: (res.title != null && res.title!.isNotEmpty)
            ? res.title!
            : state.title,
      );
      Future.microtask(() {
        if (!ref.mounted) return;
        ref.read(creditNotifierProvider.notifier).loadInitialData();
      });
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
      return false;
    }
  }

  // Skip AI Chat and populate fallback description in Step 2
  void skipToSpecs() {
    String currentDesc = state.description.trim();
    String currentTitle = state.title.trim();

    if (currentTitle.isEmpty) {
      final parts = <String>[];
      if (state.brand.isNotEmpty) parts.add(state.brand);
      if (state.model.isNotEmpty) parts.add(state.model);
      parts.add('Sản phẩm gia dụng');
      currentTitle = parts.join(' ');
    }

    if (currentDesc.isEmpty) {
      final lastAiMsg = state.chatMessages.reversed
          .where((m) => !m.isUser && !m.content.toLowerCase().startsWith('lỗi'))
          .firstOrNull;
      if (lastAiMsg != null && lastAiMsg.content.trim().isNotEmpty) {
        currentDesc = lastAiMsg.content.trim();
      } else {
        final buffer = StringBuffer();
        if (state.brand.isNotEmpty) {
          buffer.writeln('- Thương hiệu: ${state.brand}');
        }
        if (state.model.isNotEmpty) {
          buffer.writeln('- Dòng máy/Model: ${state.model}');
        }
        buffer.writeln('- Tình trạng ngoại quan: ${state.condition.label}');
        if (state.purchaseYear > 0) {
          buffer.writeln('- Năm mua: ${state.purchaseYear}');
        }
        if (state.purchaseTimeNote.isNotEmpty) {
          final purchaseDate = DateTime.tryParse(state.purchaseTimeNote);
          if (purchaseDate != null) {
            buffer.writeln(
              '- Ngày mua: ${purchaseDate.day.toString().padLeft(2, '0')}/${purchaseDate.month.toString().padLeft(2, '0')}/${purchaseDate.year}',
            );
          } else {
            buffer.writeln('- Thời gian sử dụng: ${state.purchaseTimeNote}');
          }
        }
        currentDesc = buffer.toString().trim();
      }
    }

    state = state.copyWith(
      errorMessage: null,
      title: currentTitle.isNotEmpty ? currentTitle : state.title,
      description: currentDesc.isNotEmpty ? currentDesc : state.description,
    );
  }

  // Step 2: Suggest SEO Title with AI
  Future<bool> suggestTitle() async {
    if (state.postId == null || state.isLoading) return false;

    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final title = await _repo.suggestTitle(
        postId: state.postId!,
        context: '${state.brand} ${state.model} ${state.condition.label}',
      );

      state = state.copyWith(
        isLoading: false,
        title: title.isNotEmpty ? title : state.title,
      );
      Future.microtask(() {
        if (!ref.mounted) return;
        ref.read(creditNotifierProvider.notifier).loadInitialData();
      });
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
      return false;
    }
  }

  // Step 4: AI Price Estimation (costs 1 valuation credit)
  Future<bool> estimatePrice() async {
    if (state.postId == null || state.isLoading) return false;

    state = state.copyWith(isLoading: true, errorMessage: null, needsValuationDetails: false);
    try {
      if (!state.descriptionAccepted) {
        await _repo.acceptDescription(
          postId: state.postId!,
          description: _descriptionForBackend(),
        );
      }
      final est = await _repo.estimatePrice(postId: state.postId!);
      state = state.copyWith(
        isLoading: false,
        descriptionAccepted: true,
        priceEstimation: est,
      );

      // Refresh credits balance & valuation history
      await ref.read(creditNotifierProvider.notifier).loadInitialData();
      Future.microtask(loadValuationHistory);
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.toString(),
        needsValuationDetails: e is AppException && e.statusCode == 422,
      );
      return false;
    }
  }

  Future<void> loadValuationHistory() async {
    final postId = state.postId;
    if (postId == null || postId.isEmpty) return;
    state = state.copyWith(isLoadingValuationHistory: true);
    try {
      final history = await _repo.getAiPriceEstimationHistory(postId);
      if (!ref.mounted) return;
      state = state.copyWith(
        isLoadingValuationHistory: false,
        valuationHistory: history,
      );
    } catch (_) {
      if (!ref.mounted) return;
      state = state.copyWith(isLoadingValuationHistory: false);
    }
  }

  // Step 5: Submit Post (costs 1 listing credit for normal posts)
  Future<bool> submitPost() async {
    if (state.postId == null || state.isLoading) return false;
    if (!state.highValuePolicyLoaded) {
      await loadHighValuePolicy();
      if (!state.highValuePolicyLoaded) {
        state = state.copyWith(
          errorMessage:
              'Không thể tải chính sách giá trị cao. Hãy thử lại trước khi gửi bài.',
        );
        return false;
      }
    }
    final trimmedTitle = state.title.trim();
    final trimmedDesc = stripOriginalPriceTag(state.description).trim();
    if (trimmedTitle.isEmpty || trimmedTitle.length > 255) {
      state = state.copyWith(
        errorMessage: 'Tiêu đề bài đăng phải từ 1 đến 255 ký tự.',
      );
      return false;
    }
    if (trimmedDesc.length < 10 || trimmedDesc.length > 10000) {
      state = state.copyWith(
        errorMessage: 'Nội dung mô tả phải từ 10 đến 10.000 ký tự.',
      );
      return false;
    }
    if (!state.isPriceInAllowedRange) {
      state = state.copyWith(
        errorMessage: state.userPriceVnd < CreateListingState.minSellingPriceVnd
            ? 'Vui lòng nhập giá bán tối thiểu 1.000đ.'
            : 'Giá bán không được vượt quá 1.000.000.000đ (1 tỷ VNĐ).',
      );
      return false;
    }
    if (!state.hasValidShippingDimensions) {
      state = state.copyWith(
        errorMessage: state.isLengthLessThanWidth
            ? 'Chiều dài phải lớn hơn hoặc bằng chiều rộng (Dài ≥ Rộng).'
            : 'Vui lòng nhập đầy đủ khối lượng và kích thước kiện hàng hợp lệ (≥ 1).',
      );
      return false;
    }

    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final descriptionPayload = _descriptionForBackend();

      // Sync shipping package & accepted description before submit (Web FE parity)
      await _repo.updateShippingPackage(
        postId: state.postId!,
        weightGrams: state.shippingPackage.weightGrams,
        lengthCm: state.shippingPackage.lengthCm,
        widthCm: state.shippingPackage.widthCm,
        heightCm: state.shippingPackage.heightCm,
      );
      if (!state.descriptionAccepted) {
        await _repo.acceptDescription(
          postId: state.postId!,
          description: descriptionPayload,
        );
      }

      final submitData = <String, dynamic>{
        'title': trimmedTitle,
        'description': descriptionPayload,
        'price': state.userPriceVnd,
        'shippingWeight': state.shippingPackage.weightGrams,
        'shippingLength': state.shippingPackage.lengthCm,
        'shippingWidth': state.shippingPackage.widthCm,
        'shippingHeight': state.shippingPackage.heightCm,
      };

      final res = await _repo.submitPost(
        postId: state.postId!,
        data: submitData,
      );

      state = state.copyWith(
        isLoading: false,
        descriptionAccepted: true,
        isSubmitted: !res.isRejected && !res.isInsufficientCredit,
        submitResponse: res,
      );

      // Refresh credits and seller listings
      await ref.read(creditNotifierProvider.notifier).loadInitialData();
      await ref.read(sellerListingsNotifierProvider.notifier).loadListings();
      return !res.isRejected && !res.isInsufficientCredit;
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
      return false;
    }
  }

  void reset() {
    state = CreateListingState(
      purchaseYear: DateTime.now().year,
      highValueThreshold: state.highValueThreshold,
      highValuePolicyLoaded: state.highValuePolicyLoaded,
      highValuePolicyLoadFailed: state.highValuePolicyLoadFailed,
      vehicleCatalog: state.vehicleCatalog,
      vehicleCatalogLoading: state.vehicleCatalogLoading,
      vehicleCatalogError: state.vehicleCatalogError,
    );
    if (!state.highValuePolicyLoaded) {
      Future.microtask(loadHighValuePolicy);
    }
    if (state.vehicleCatalog == null && !state.vehicleCatalogLoading) {
      Future.microtask(loadShippingVehicleCatalog);
    }
  }
}

final createListingNotifierProvider =
    NotifierProvider<CreateListingNotifier, CreateListingState>(
      CreateListingNotifier.new,
    );
