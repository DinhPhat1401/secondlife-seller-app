import 'dart:io';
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
  final int step; // 0 to 5
  final bool isLoading;
  final String? errorMessage;
  final String? postId;
  final String? aiSessionId;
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
  final double userPriceVnd;
  final ShippingPackageModel shippingPackage;
  final String packageWeightUnit;
  final String packageDimensionUnit;
  final bool descriptionAccepted;
  final bool isSubmitted;
  final double highValueThreshold;
  final bool highValuePolicyLoaded;
  final bool highValuePolicyLoadFailed;
  final PostSubmitResponseModel? submitResponse;

  const CreateListingState({
    this.step = 0,
    this.isLoading = false,
    this.errorMessage,
    this.postId,
    this.aiSessionId,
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
    this.userPriceVnd = 0.0,
    this.shippingPackage = const ShippingPackageModel(),
    this.packageWeightUnit = 'g',
    this.packageDimensionUnit = 'cm',
    this.descriptionAccepted = false,
    this.isSubmitted = false,
    this.highValueThreshold = 0.0,
    this.highValuePolicyLoaded = false,
    this.highValuePolicyLoadFailed = false,
    this.submitResponse,
  });

  CreateListingState copyWith({
    int? step,
    bool? isLoading,
    String? errorMessage,
    String? postId,
    String? aiSessionId,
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
    double? userPriceVnd,
    ShippingPackageModel? shippingPackage,
    String? packageWeightUnit,
    String? packageDimensionUnit,
    bool? descriptionAccepted,
    bool? isSubmitted,
    double? highValueThreshold,
    bool? highValuePolicyLoaded,
    bool? highValuePolicyLoadFailed,
    PostSubmitResponseModel? submitResponse,
  }) {
    return CreateListingState(
      step: step ?? this.step,
      isLoading: isLoading ?? this.isLoading,
      errorMessage: errorMessage,
      postId: postId ?? this.postId,
      aiSessionId: aiSessionId ?? this.aiSessionId,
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
      priceEstimation: priceEstimation ?? this.priceEstimation,
      userPriceVnd: userPriceVnd ?? this.userPriceVnd,
      shippingPackage: shippingPackage ?? this.shippingPackage,
      packageWeightUnit: packageWeightUnit ?? this.packageWeightUnit,
      packageDimensionUnit: packageDimensionUnit ?? this.packageDimensionUnit,
      descriptionAccepted: descriptionAccepted ?? this.descriptionAccepted,
      isSubmitted: isSubmitted ?? this.isSubmitted,
      highValueThreshold: highValueThreshold ?? this.highValueThreshold,
      highValuePolicyLoaded:
          highValuePolicyLoaded ?? this.highValuePolicyLoaded,
      highValuePolicyLoadFailed:
          highValuePolicyLoadFailed ?? this.highValuePolicyLoadFailed,
      submitResponse: submitResponse ?? this.submitResponse,
    );
  }

  bool get isHighValueListing =>
      highValuePolicyLoaded && userPriceVnd > highValueThreshold;

  bool get isLengthLessThanWidth =>
      shippingPackage.lengthCm > 0 &&
      shippingPackage.widthCm > 0 &&
      shippingPackage.lengthCm < shippingPackage.widthCm;
}

class CreateListingNotifier extends Notifier<CreateListingState> {
  @override
  CreateListingState build() {
    Future.microtask(loadHighValuePolicy);
    return CreateListingState(purchaseYear: DateTime.now().year);
  }

  PostRepository get _repo => ref.read(postRepositoryProvider);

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
  }) {
    state = CreateListingState(
      // FE resumes an existing draft at Step 2 (index 1). Keep the existing
      // post and images so reopening never creates or scans a second post.
      step: 1,
      postId: postId,
      title: title,
      description: description,
      condition: ApplianceCondition.fromCode(itemCondition),
      userPriceVnd: price,
      shippingPackage: shippingPackage,
      existingPhotoUrls: imageUrls,
      categoryId: categoryId,
      itemId: itemId,
      brand: brand ?? '',
      model: model ?? '',
      purchasePriceVnd: purchasePriceVnd ?? 0,
      purchaseYear: purchaseYear ?? DateTime.now().year,
      purchaseTimeNote: purchaseTimeNote ?? '',
      descriptionAccepted: false,
      highValueThreshold: state.highValueThreshold,
      highValuePolicyLoaded: state.highValuePolicyLoaded,
      highValuePolicyLoadFailed: state.highValuePolicyLoadFailed,
    );
    if (!state.highValuePolicyLoaded) {
      Future.microtask(loadHighValuePolicy);
    }
  }

  void goToStep(int step) {
    if (step >= 0 && step <= 4) {
      state = state.copyWith(step: step);
    }
  }

  Future<bool> saveDraft() async {
    if (state.postId == null) return false;
    try {
      final draftData = {
        if (state.title.isNotEmpty) 'title': state.title,
        if (state.description.isNotEmpty) 'description': state.description,
        if (state.brand.isNotEmpty) 'brand': state.brand,
        if (state.model.isNotEmpty) 'model': state.model,
        'conditionGrade': state.condition.code,
        'shippingWeight': state.shippingPackage.weightGrams,
        'shippingLength': state.shippingPackage.lengthCm,
        'shippingWidth': state.shippingPackage.widthCm,
        'shippingHeight': state.shippingPackage.heightCm,
        ..._packageUnitPayload(),
      };
      await _repo.updateDraft(postId: state.postId!, data: draftData);
      return true;
    } catch (_) {
      return false;
    }
  }

  // Save Step 2 (Description + Package) and advance to Step 3 (Accept Description)
  Future<bool> saveAndProceedToAccept() async {
    if (state.description.trim().isEmpty) {
      state = state.copyWith(
        errorMessage: 'Vui lòng hoàn tất hoặc nhập nội dung mô tả sản phẩm',
      );
      return false;
    }
    if (state.shippingPackage.weightGrams <= 0) {
      state = state.copyWith(
        errorMessage: 'Vui lòng nhập trọng lượng kiện hàng (≥ 1g)',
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

    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      await saveDraft();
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
    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      await saveDraft();
      await _repo.acceptDescription(
        postId: state.postId!,
        description: state.description,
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
  }) {
    state = state.copyWith(
      categoryId: categoryId ?? state.categoryId,
      itemId: itemId ?? state.itemId,
      brand: brand ?? state.brand,
      model: model ?? state.model,
      purchaseYear: purchaseYear ?? state.purchaseYear,
      condition: condition ?? state.condition,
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
    state = state.copyWith(description: desc);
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

  void setPackageUnits({String? weightUnit, String? dimensionUnit}) {
    state = state.copyWith(
      packageWeightUnit: weightUnit,
      packageDimensionUnit: dimensionUnit,
    );
  }

  Map<String, dynamic> _packageUnitPayload() {
    final pkg = state.shippingPackage;
    final weightDivisor = state.packageWeightUnit == 'kg' ? 1000 : 1;
    final dimensionDivisor = state.packageDimensionUnit == 'm' ? 100 : 1;
    return {
      'packageWeightValue': pkg.weightGrams / weightDivisor,
      'packageWeightUnit': state.packageWeightUnit,
      'packageLengthValue': pkg.lengthCm / dimensionDivisor,
      'packageWidthValue': pkg.widthCm / dimensionDivisor,
      'packageHeightValue': pkg.heightCm / dimensionDivisor,
      'packageDimensionUnit': state.packageDimensionUnit,
    };
  }

  // Step 1: Upload photos & Init Post with AI Vision
  Future<bool> initPost() async {
    final isExistingDraft = state.postId != null;
    if (!isExistingDraft && state.photos.length < 3) {
      state = state.copyWith(
        errorMessage: 'Vui lòng chọn ít nhất 3 ảnh thiết bị',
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
        errorMessage: 'Vui lòng chọn Danh Mục Thiết Bị trước khi phân tích AI',
      );
      return false;
    }
    if (!isExistingDraft && DateTime.tryParse(state.purchaseTimeNote) == null) {
      state = state.copyWith(
        errorMessage: 'Vui lòng chọn ngày, tháng, năm mua sản phẩm',
      );
      return false;
    }

    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      if (isExistingDraft) {
        if (state.aiSessionId != null && state.aiSessionId!.isNotEmpty) {
          state = state.copyWith(isLoading: false, errorMessage: null, step: 1);
          return true;
        }
        final templateText = await _repo.getDraftQuestionTemplate(
          state.postId!,
        );
        final response = await _repo.sendAiChat(
          postId: state.postId,
          message:
              'Tôi đang chỉnh sửa bản nháp sản phẩm gia dụng. '
              'Danh mục: ${state.categoryId}; loại sản phẩm: ${state.itemId}; '
              'thương hiệu: ${state.brand}; model: ${state.model}; '
              'tình trạng: ${state.condition.label}. '
              'Đây là bộ câu hỏi sản phẩm đã được hệ thống chọn: '
              '$templateText. Hãy dùng các câu hỏi này làm ngữ cảnh cho '
              'cuộc hội thoại để hoàn thiện mô tả; không tạo lại bộ câu hỏi.',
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
        itemCondition: state.condition.code,
        brand: state.brand,
        model: state.model,
      );

      final initialMessages = <AiChatMessageModel>[];
      // When the backend returns a question template, render it as interactive
      // survey cards below instead of duplicating the raw markdown in chat.
      if (res.initialMessage.isNotEmpty && res.suggestedQuestions.isEmpty) {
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
        postId: res.postId,
        aiSessionId: res.aiSessionId,
        suggestedQuestions: res.suggestedQuestions,
        chatMessages: initialMessages,
        description: (res.visualReport != null && res.visualReport!.isNotEmpty)
            ? res.visualReport!
            : state.description,
        step: 1, // Advance to AI Chat step
      );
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
    if (state.purchaseYear > 0)
      promptBuffer.write('Năm mua: ${state.purchaseYear}. ');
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
    if (extraNote != null && extraNote.isNotEmpty)
      promptBuffer.write('$extraNote. ');
    promptBuffer.write(
      'Viết bài mô tả súc tích (khoảng 150-200 từ), kết câu trọn vẹn, không viết dở dang.',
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
        title: (res.title != null && res.title!.isNotEmpty)
            ? res.title!
            : state.title,
      );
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
        if (state.brand.isNotEmpty)
          buffer.writeln('- Thương hiệu: ${state.brand}');
        if (state.model.isNotEmpty)
          buffer.writeln('- Dòng máy/Model: ${state.model}');
        buffer.writeln('- Tình trạng ngoại quan: ${state.condition.label}');
        if (state.purchaseYear > 0)
          buffer.writeln('- Năm mua: ${state.purchaseYear}');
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
        buffer.writeln(
          '- Tình trạng vận hành: Thiết bị hoạt động tốt, đầy đủ chức năng.',
        );
        currentDesc = buffer.toString().trim();
      }
    }

    state = state.copyWith(
      errorMessage: null,
      title: currentTitle.isNotEmpty ? currentTitle : state.title,
      description: currentDesc.isNotEmpty ? currentDesc : state.description,
    );
  }

  // Step 3: Suggest SEO Title with AI
  Future<void> suggestTitle() async {
    if (state.postId == null) return;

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
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
    }
  }

  // Step 4: AI Price Estimation (costs 1 valuation credit)
  Future<bool> estimatePrice() async {
    if (state.postId == null) return false;

    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final est = await _repo.estimatePrice(postId: state.postId!);
      state = state.copyWith(
        isLoading: false,
        priceEstimation: est,
        userPriceVnd: est.estimatedPrice > 0
            ? est.estimatedPrice
            : state.userPriceVnd,
      );

      // Refresh credits balance
      await ref.read(creditNotifierProvider.notifier).loadInitialData();
      return true;
    } catch (e) {
      state = state.copyWith(isLoading: false, errorMessage: e.toString());
      return false;
    }
  }

  // Step 6: Submit Post (costs 1 listing credit)
  Future<bool> submitPost() async {
    if (state.postId == null) return false;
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
    if (state.isLengthLessThanWidth) {
      state = state.copyWith(
        errorMessage:
            'Chiều dài phải lớn hơn hoặc bằng chiều rộng (Dài ≥ Rộng).',
      );
      return false;
    }

    state = state.copyWith(isLoading: true, errorMessage: null);
    try {
      final submitData = {
        'title': state.title,
        'description': state.description,
        'price': state.userPriceVnd,
        'brand': state.brand,
        'model': state.model,
        'conditionGrade': state.condition.code,
        'shippingWeight': state.shippingPackage.weightGrams,
        'shippingLength': state.shippingPackage.lengthCm,
        'shippingWidth': state.shippingPackage.widthCm,
        'shippingHeight': state.shippingPackage.heightCm,
        'packageWeightGrams': state.shippingPackage.weightGrams,
        'packageLengthCm': state.shippingPackage.lengthCm,
        'packageWidthCm': state.shippingPackage.widthCm,
        'packageHeightCm': state.shippingPackage.heightCm,
        ..._packageUnitPayload(),
      };

      final res = await _repo.submitPost(
        postId: state.postId!,
        data: submitData,
      );

      state = state.copyWith(
        isLoading: false,
        isSubmitted: true,
        submitResponse: res,
      );

      // Refresh credits and seller listings
      await ref.read(creditNotifierProvider.notifier).loadInitialData();
      await ref.read(sellerListingsNotifierProvider.notifier).loadListings();
      return true;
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
    );
    if (!state.highValuePolicyLoaded) {
      Future.microtask(loadHighValuePolicy);
    }
  }
}

final createListingNotifierProvider =
    NotifierProvider<CreateListingNotifier, CreateListingState>(
      CreateListingNotifier.new,
    );
