import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:secondlife_app_seller/core/theme/app_colors.dart';
import 'package:secondlife_app_seller/features/credits/presentation/credit_providers.dart';
import 'package:secondlife_app_seller/features/listings/domain/post_models.dart';
import 'package:secondlife_app_seller/features/listings/domain/shipping_specs_sync.dart';
import 'package:secondlife_app_seller/features/listings/presentation/create_listing_providers.dart';
import 'package:secondlife_app_seller/shared/widgets/sl_button.dart';

class Step2AiChat extends ConsumerStatefulWidget {
  const Step2AiChat({super.key});

  @override
  ConsumerState<Step2AiChat> createState() => _Step2AiChatState();
}

class _Step2AiChatState extends ConsumerState<Step2AiChat> {
  final Map<int, TextEditingController> _answerControllers = {};
  final _titleController = TextEditingController();
  final _descController = TextEditingController();

  bool _isAiMode = true;
  bool _previewMarkdown = false;
  String? _aiSuccessNotice;

  @override
  void initState() {
    super.initState();
    final state = ref.read(createListingNotifierProvider);
    _isAiMode = state.initMode != 'manual';
    _titleController.text = state.title;
    _descController.text = state.description;
  }

  @override
  void dispose() {
    for (final controller in _answerControllers.values) {
      controller.dispose();
    }
    _titleController.dispose();
    _descController.dispose();
    super.dispose();
  }

  void _syncSpecsToDescription() {
    final state = ref.read(createListingNotifierProvider);
    final pkg = state.shippingPackage;
    final updated = upsertShippingSpecsInDescription(
      description: _descController.text,
      weightKg: pkg.weightGrams > 0 ? pkg.weightGrams / 1000.0 : null,
      lengthCm: pkg.lengthCm > 0 ? pkg.lengthCm.toDouble() : null,
      widthCm: pkg.widthCm > 0 ? pkg.widthCm.toDouble() : null,
      heightCm: pkg.heightCm > 0 ? pkg.heightCm.toDouble() : null,
      canDisassemble: state.canDisassemble,
    );
    setState(() {
      _descController.text = updated;
    });
    ref.read(createListingNotifierProvider.notifier).setDescription(updated);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Đã đồng bộ thông số kiện hàng vào mô tả sản phẩm.'),
        backgroundColor: AppColors.success,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  List<String> _answerSuggestions(String question) {
    final exampleMatch = RegExp(r'\(([^)]*)\)').firstMatch(question);
    if (exampleMatch != null) {
      final examples = exampleMatch
          .group(1)!
          .replaceFirst(
            RegExp(
              r'^(?:ví\s*dụ|vd|gợi\s*ý|example)\s*[:：-]?\s*',
              caseSensitive: false,
            ),
            '',
          )
          .split(RegExp(r'[,;]\s*'))
          .map((answer) => answer.trim())
          .where((answer) => answer.isNotEmpty && answer.length < 65)
          .toList();
      if (examples.isNotEmpty) return examples.take(6).toList();
    }
    final q = question.toLowerCase();
    if (q.contains('inch') || q.contains('tivi') && q.contains('kích thước')) {
      return [
        '32 inch',
        '43 inch',
        '50 inch',
        '55 inch',
        '65 inch',
        'Trên 75 inch',
      ];
    }
    if (q.contains('btu') ||
        q.contains('hp') ||
        q.contains('công suất làm lạnh')) {
      return [
        '1 HP - 9000 BTU',
        '1.5 HP - 12000 BTU',
        '2 HP - 18000 BTU',
        '2.5 HP - 24000 BTU',
      ];
    }
    if (q.contains('dung tích') || q.contains('lít')) {
      return ['Dưới 100 lít', '150 - 250 lít', '260 - 400 lít', 'Trên 400 lít'];
    }
    if (q.contains('giặt') && (q.contains('kg') || q.contains('khối lượng'))) {
      return ['Dưới 8 kg', '8.5 - 9.5 kg', '10 - 11 kg', 'Trên 12 kg'];
    }
    if (q.contains('công suất') || q.contains('watt')) {
      return ['Dưới 1000W', '1500W - 2000W', 'Trên 2000W', 'Bếp đôi 4000W'];
    }
    if (q.contains('inch') ||
        q.contains('độ phân giải') ||
        q.contains('smart tv')) {
      return ['Full HD', 'Smart TV 4K UHD', 'QLED 4K', 'OLED'];
    }
    if (q.contains('tần suất') || q.contains('sử dụng') || q.contains('dùng')) {
      return [
        'Mỗi ngày',
        '2–3 lần mỗi tuần',
        'Dùng ít, còn mới',
        'Đã sử dụng thường xuyên',
      ];
    }
    if (q.contains('ngoại quan') ||
        (q.contains('tình trạng') && !q.contains('vận hành') && !q.contains('hoạt động')) ||
        q.contains('trầy') ||
        q.contains('phụ kiện')) {
      return [
        'Ngoại hình đẹp, ít trầy xước',
        'Có vài vết xước nhẹ',
        'Có dấu hiệu đã qua sử dụng',
        'Đầy đủ phụ kiện',
      ];
    }
    if (q.contains('vận hành') ||
        q.contains('hoạt động') ||
        q.contains('kỹ thuật') ||
        q.contains('bảo hành') ||
        q.contains('sửa chữa')) {
      return [
        'Chưa kiểm tra',
        'Máy chạy ổn định',
        'Có lỗi nhỏ đã nêu rõ',
        'Đã từng sửa chữa',
      ];
    }
    if (q.contains('dung tích') ||
        q.contains('kích thước') ||
        q.contains('công suất')) {
      return [
        'Nhỏ / dưới 100 lít',
        'Tầm trung',
        'Dung tích lớn',
        'Tôi sẽ bổ sung thông số',
      ];
    }
    if (q.contains('thiết kế') ||
        q.contains('công nghệ') ||
        q.contains('tính năng')) {
      return [
        'Thiết kế tiêu chuẩn, dễ sử dụng',
        'Có Inverter tiết kiệm điện',
        'Có nhiều chế độ tiện ích',
        'Tôi chưa rõ thông số',
      ];
    }
    return [
      'Hoạt động tốt, dùng ổn định',
      'Ngoại hình còn đẹp',
      'Có trầy xước nhẹ do sử dụng',
      'Tôi sẽ bổ sung chi tiết sau',
    ];
  }

  String _questionLabel(String question) => question
      .replaceAll('**', '')
      .replaceFirst(RegExp(r'\s*\([^)]*\)\s*$'), '')
      .trim();

  TextEditingController _answerController(int index) =>
      _answerControllers.putIfAbsent(index, TextEditingController.new);

  bool _isAnswerSelected(int index, String answer) => _answerController(index)
      .text
      .split(RegExp(r'[,;\n]+'))
      .map((value) => value.trim().toLowerCase())
      .contains(answer.trim().toLowerCase());

  void _toggleAnswerSuggestion(int index, String answer) {
    final controller = _answerController(index);
    final selected = controller.text
        .split(RegExp(r'[,;\n]+'))
        .map((value) => value.trim())
        .where((value) => value.isNotEmpty)
        .toList();
    final existing = selected.indexWhere(
      (value) => value.toLowerCase() == answer.trim().toLowerCase(),
    );
    if (existing >= 0) {
      selected.removeAt(existing);
    } else {
      selected.add(answer.trim());
    }
    setState(() {
      controller.text = selected.join(', ');
      controller.selection = TextSelection.collapsed(
        offset: controller.text.length,
      );
    });
  }

  int _answeredCount(List<String> questions) {
    var count = 0;
    for (var i = 0; i < questions.length; i++) {
      if (_answerController(i).text.trim().isNotEmpty) {
        count++;
      }
    }
    return count;
  }

  Future<void> _handleSendAnswersToAi(List<String> questions) async {
    final state = ref.read(createListingNotifierProvider);
    if (state.isLoading) return;

    final answers = <String>[];
    for (final entry in questions.asMap().entries) {
      final answer = _answerController(entry.key).text.trim();
      if (answer.isNotEmpty) {
        answers.add('${_questionLabel(entry.value)}: $answer');
      }
    }

    if (questions.isNotEmpty && answers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Vui lòng điền câu trả lời cho ít nhất một câu hỏi trước khi gửi cho AI.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    // Fallback when there is no active AI session (matches Web FE handleApplyAnswersToDescription)
    if (state.aiSessionId == null || state.aiSessionId!.isEmpty) {
      final buffer = StringBuffer();
      if (_descController.text.trim().isNotEmpty) {
        buffer.writeln(_descController.text.trim());
        buffer.writeln();
      }
      if (answers.isNotEmpty) {
        buffer.writeln('**Hiện trạng thực tế sản phẩm:**');
        for (final line in answers) {
          buffer.writeln('- $line');
        }
      }
      final applied = buffer.toString().trim();
      if (applied.isNotEmpty) {
        setState(() {
          _descController.text = applied;
          _aiSuccessNotice =
              'Đã áp dụng các câu trả lời khảo sát vào mô tả bên dưới.';
        });
        ref
            .read(createListingNotifierProvider.notifier)
            .setDescription(applied);
      }
      return;
    }

    final extraNote = answers.isNotEmpty
        ? 'Khảo sát hiện trạng thực tế từ người bán: ${answers.join(', ')}'
        : null;

    final success = await ref
        .read(createListingNotifierProvider.notifier)
        .finalizeDescription(extraNote);
    if (success && mounted) {
      final updatedState = ref.read(createListingNotifierProvider);
      setState(() {
        _descController.text = updatedState.description;
        if (updatedState.title.isNotEmpty) {
          _titleController.text = updatedState.title;
        }
        _aiSuccessNotice =
            'AI đã hoàn thiện mô tả và tiêu đề thành công. Hãy kiểm tra và điều chỉnh bên dưới.';
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'AI đã tổng hợp mô tả và tiêu đề thành công! Hãy kiểm tra và điều chỉnh bên dưới.',
          ),
          backgroundColor: AppColors.success,
          behavior: SnackBarBehavior.floating,
        ),
      );
    } else if (mounted) {
      final err =
          ref.read(createListingNotifierProvider).errorMessage ??
          'Không thể tổng hợp bài mô tả từ AI';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(err),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 4),
        ),
      );
    }
  }

  bool _isRedundantStep1Question(String q) {
    final lower = q.trim().toLowerCase();
    if (lower.isEmpty) return true;
    if (lower.contains('bảo hành') || lower.contains('chính hãng')) {
      return false;
    }
    final isTvScreenInch = RegExp(r'inch|màn hình|tivi|\btv\b').hasMatch(lower);
    final isWasherCapacity = RegExp(
      r'(giặt|sấy).*(khối lượng|kg)|(khối lượng|kg).*(giặt|sấy)',
    ).hasMatch(lower);
    if (!isTvScreenInch &&
        RegExp(
          r'kích thước thực tế|kích thước khổ|kích thước tổng thể|dài\s*[x×]\s*rộng|rộng\s*[x×]\s*dài|dài\s*rộng\s*cao|độ dày bao nhiêu|khổ nệm|khổ giường|kích thước\s*(của|đóng gói|kiện hàng)|thông số kích thước',
        ).hasMatch(lower)) {
      return true;
    }
    if (!isWasherCapacity &&
        RegExp(
          r'trọng lượng|cân nặng|nặng bao nhiêu|khối lượng đóng gói|khối lượng kiện hàng',
        ).hasMatch(lower)) {
      return true;
    }
    if (RegExp(
      r'tháo rời|thương hiệu|hãng sản xuất|hãng gì|năm mua|ngày mua|mua từ bao giờ|mua khi nào|đã dùng bao lâu|giá mua mới|giá lúc mua|giá gốc|giá bán mong muốn',
    ).hasMatch(lower)) {
      return true;
    }
    return false;
  }

  Widget _buildModeSwitcher() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(9),
              onTap: () => setState(() => _isAiMode = false),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: !_isAiMode ? Colors.white : Colors.transparent,
                  borderRadius: BorderRadius.circular(9),
                  boxShadow: !_isAiMode
                      ? [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.05),
                            blurRadius: 4,
                            offset: const Offset(0, 1),
                          ),
                        ]
                      : null,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.edit_note_rounded,
                      size: 16,
                      color: !_isAiMode
                          ? AppColors.textPrimary
                          : AppColors.textSecondary,
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        'Tự đăng bài',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: !_isAiMode
                              ? AppColors.textPrimary
                              : AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(9),
              onTap: () => setState(() => _isAiMode = true),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: _isAiMode ? AppColors.primary : Colors.transparent,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.auto_awesome,
                      size: 15,
                      color: _isAiMode
                          ? Colors.white
                          : AppColors.textSecondary,
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                      child: Text(
                        'Chat với AI',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: _isAiMode
                              ? Colors.white
                              : AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAiQuestionnaireCard(CreateListingState state, int? chatCredits) {
    final filteredQuestions = state.suggestedQuestions
        .where((q) => !_isRedundantStep1Question(q))
        .toList();
    final answered = _answeredCount(filteredQuestions);
    final total = filteredQuestions.length;
    final progress = total > 0 ? answered / total : 0.0;
    final canSubmit = !state.isLoading &&
        (filteredQuestions.isEmpty || answered > 0);

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: AppColors.primaryLight.withValues(alpha: 0.3),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(16),
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(7),
                  decoration: const BoxDecoration(
                    color: AppColors.primary,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.auto_awesome,
                    color: Colors.white,
                    size: 16,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Khảo sát chi tiết sản phẩm cùng AI',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 13,
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        filteredQuestions.isNotEmpty
                            ? 'Trả lời câu hỏi bên dưới rồi bấm gửi để AI tự động viết mô tả hoàn chỉnh.'
                            : 'Bấm nút bên dưới để AI tổng hợp mô tả dựa trên ảnh và thông tin bước 1.',
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.textSecondary,
                          height: 1.3,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Progress Bar when questions exist
          if (filteredQuestions.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          'Tiến độ: $answered/$total câu đã trả lời',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '${(progress * 100).round()}%',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(99),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 6,
                      backgroundColor: AppColors.primaryLight.withValues(
                        alpha: 0.35,
                      ),
                      valueColor: const AlwaysStoppedAnimation<Color>(
                        AppColors.primary,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Question Cards
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: filteredQuestions.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final question = entry.value;
                  final controller = _answerController(idx);
                  final hasAnswer = controller.text.trim().isNotEmpty;

                  return Container(
                    width: double.infinity,
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: hasAnswer
                            ? AppColors.success.withValues(alpha: 0.55)
                            : AppColors.border,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 22,
                              height: 22,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: hasAnswer
                                    ? AppColors.success
                                    : AppColors.textPrimary,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: hasAnswer
                                  ? const Icon(
                                      Icons.check_rounded,
                                      size: 14,
                                      color: Colors.white,
                                    )
                                  : Text(
                                      '${idx + 1}',
                                      style: const TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.white,
                                      ),
                                    ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _questionLabel(question),
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary,
                                  height: 1.35,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Gợi ý nhanh (chọn nhiều):',
                          style: TextStyle(
                            fontSize: 10.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Wrap(
                          spacing: 6,
                          runSpacing: 2,
                          children: _answerSuggestions(question).map((answer) {
                            final isSelected = _isAnswerSelected(idx, answer);
                            return ActionChip(
                              visualDensity: VisualDensity.compact,
                              avatar: Icon(
                                isSelected
                                    ? Icons.check_rounded
                                    : Icons.add_rounded,
                                size: 13,
                                color: isSelected
                                    ? Colors.white
                                    : AppColors.primary,
                              ),
                              label: Text(
                                answer,
                                style: TextStyle(
                                  fontSize: 10.5,
                                  color: isSelected
                                      ? Colors.white
                                      : AppColors.textPrimary,
                                ),
                              ),
                              backgroundColor: isSelected
                                  ? AppColors.primary
                                  : AppColors.primaryLight.withValues(
                                      alpha: 0.35,
                                    ),
                              side: BorderSide(
                                color: AppColors.primary.withValues(
                                  alpha: 0.25,
                                ),
                              ),
                              onPressed: () =>
                                  _toggleAnswerSuggestion(idx, answer),
                            );
                          }).toList(),
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          controller: controller,
                          minLines: 1,
                          maxLines: 3,
                          onChanged: (_) => setState(() {}),
                          style: const TextStyle(fontSize: 12),
                          decoration: InputDecoration(
                            hintText:
                                'Nhập câu trả lời hoặc chọn gợi ý phía trên',
                            hintStyle: const TextStyle(
                              fontSize: 11.5,
                              color: AppColors.textMuted,
                            ),
                            isDense: true,
                            filled: true,
                            fillColor: AppColors.background,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 9,
                            ),
                            suffixIcon: hasAnswer
                                ? IconButton(
                                    icon: const Icon(
                                      Icons.close_rounded,
                                      size: 16,
                                      color: AppColors.textSecondary,
                                    ),
                                    onPressed: () {
                                      setState(() {
                                        controller.clear();
                                      });
                                    },
                                  )
                                : null,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(9),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
          ],

          // Success notice
          if (_aiSuccessNotice != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              child: Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.success.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: AppColors.success.withValues(alpha: 0.35),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.check_circle_outline_rounded,
                      size: 16,
                      color: AppColors.success,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _aiSuccessNotice!,
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.success,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

          // Single unified Primary Action Button (matches Web FE "Gửi AI hoàn thiện mô tả")
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SlButton(
                  text: state.isLoading
                      ? 'AI đang viết mô tả...'
                      : (chatCredits != null
                            ? 'Gửi AI hoàn thiện mô tả (-1 credit • còn $chatCredits)'
                            : 'Gửi AI hoàn thiện mô tả'),
                  icon: state.isLoading
                      ? null
                      : const Icon(Icons.auto_awesome, size: 16),
                  isLoading: state.isLoading,
                  onPressed: canSubmit
                      ? () => _handleSendAnswersToAi(filteredQuestions)
                      : null,
                ),
                if (state.errorMessage != null &&
                    state.errorMessage!.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.errorLight,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      state.errorMessage!,
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.error,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _proceedToStep3() async {
    final notifier = ref.read(createListingNotifierProvider.notifier);
    final trimmedTitle = _titleController.text.trim();
    final trimmedDesc = _descController.text.trim();
    notifier.setTitle(trimmedTitle);
    notifier.setDescription(trimmedDesc);

    if (trimmedTitle.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Vui lòng nhập Tiêu Đề Bài Viết'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }
    if (trimmedTitle.length > 255) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Tiêu đề bài viết tối đa 255 ký tự'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    if (trimmedDesc.length < 10) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Vui lòng nhập Nội Dung Mô Tả Sản Phẩm tối thiểu 10 ký tự',
          ),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }
    if (trimmedDesc.length > 10000) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Nội dung mô tả không được vượt quá 10.000 ký tự'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    final ok = await notifier.saveAndProceedToAccept();
    if (!ok && mounted) {
      final err =
          ref.read(createListingNotifierProvider).errorMessage ??
          'Lỗi lưu thông tin';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(err), backgroundColor: AppColors.error),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(createListingNotifierProvider);
    final creditState = ref.watch(creditNotifierProvider);
    final chatCredits = creditState.balance?.chatCredits;

    final w = state.shippingPackage.weightGrams;
    final l = state.shippingPackage.lengthCm;
    final wid = state.shippingPackage.widthCm;
    final h = state.shippingPackage.heightCm;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ==========================================
          // 1. MODE SWITCHER & AI QUESTIONNAIRE (Web FE Parity)
          // ==========================================
          _buildModeSwitcher(),
          const SizedBox(height: 12),

          if (_isAiMode)
            _buildAiQuestionnaireCard(state, chatCredits)
          else
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.border),
              ),
              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.info_outline_rounded,
                    size: 16,
                    color: AppColors.textSecondary,
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Bạn đang ở chế độ tự đăng bài. Hãy mô tả cụ thể tình trạng, chức năng và phụ kiện đi kèm bên dưới để hạn chế khiếu nại sau này.',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: AppColors.textSecondary,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 16),

          // ==========================================
          // 2. TITLE & DESCRIPTION SECTION
          // ==========================================
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    const Text(
                      'Tiêu Đề Bài Viết *',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                    TextButton.icon(
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        minimumSize: Size.zero,
                      ),
                      icon: const Icon(
                        Icons.auto_awesome,
                        size: 14,
                        color: AppColors.primary,
                      ),
                      label: const Text(
                        'Gợi Ý AI',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: AppColors.primary,
                        ),
                      ),
                      onPressed: state.isLoading
                          ? null
                          : () async {
                              final ok = await ref
                                  .read(createListingNotifierProvider.notifier)
                                  .suggestTitle();
                              if (!context.mounted) return;
                              if (ok) {
                                final t = ref
                                    .read(createListingNotifierProvider)
                                    .title;
                                if (t.isNotEmpty) {
                                  setState(() => _titleController.text = t);
                                }
                              } else {
                                final err =
                                    ref
                                        .read(createListingNotifierProvider)
                                        .errorMessage ??
                                    'Không thể gợi ý tiêu đề AI lúc này.';
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(err),
                                    backgroundColor: AppColors.error,
                                  ),
                                );
                              }
                            },
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                TextField(
                  controller: _titleController,
                  maxLength: 255,
                  style: const TextStyle(fontSize: 13),
                  decoration: InputDecoration(
                    hintText:
                        'VD: Nồi cơm điện BlueStone 1,8 lít',
                    hintStyle: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textMuted,
                    ),
                    filled: true,
                    fillColor: AppColors.background,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 12,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: AppColors.border),
                    ),
                  ),
                  onChanged: (v) => ref
                      .read(createListingNotifierProvider.notifier)
                      .setTitle(v),
                ),
                const SizedBox(height: 14),

                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 8,
                  runSpacing: 4,
                  children: [
                    const Text(
                      'Nội Dung Mô Tả Sản Phẩm *',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 13,
                      ),
                    ),
                    InkWell(
                      onTap: () =>
                          setState(() => _previewMarkdown = !_previewMarkdown),
                      child: Text(
                        _previewMarkdown ? 'Chỉnh sửa' : 'Xem trước',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                _previewMarkdown
                    ? Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppColors.background,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.border),
                        ),
                        constraints: const BoxConstraints(minHeight: 120),
                        child: MarkdownBody(
                          data: _descController.text.isNotEmpty
                              ? _descController.text
                              : '*Chưa có nội dung*',
                        ),
                      )
                    : TextField(
                        controller: _descController,
                        maxLines: 6,
                        maxLength: 10000,
                        style: const TextStyle(fontSize: 12),
                        decoration: InputDecoration(
                          hintText:
                              'Nhập mô tả chi tiết (tối thiểu 10 ký tự): tình trạng thực tế, linh kiện, lý do thanh lý...',
                          hintStyle: const TextStyle(
                            fontSize: 11,
                            color: AppColors.textMuted,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide: const BorderSide(
                              color: AppColors.border,
                            ),
                          ),
                          contentPadding: const EdgeInsets.all(12),
                        ),
                        onChanged: (v) => ref
                            .read(createListingNotifierProvider.notifier)
                            .setDescription(v),
                      ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // ==========================================
          // 3. PRODUCT CONDITION SELECTOR (4 LEVELS)
          // ==========================================
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(
                      Icons.verified_outlined,
                      size: 18,
                      color: AppColors.primary,
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Tình trạng sản phẩm *',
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
                Column(
                  children: ApplianceCondition.values.map((cond) {
                    final isSelected = state.condition == cond;
                    return InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () {
                        ref
                            .read(createListingNotifierProvider.notifier)
                            .updateBasicSpecs(condition: cond);
                      },
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? AppColors.primary.withValues(alpha: 0.06)
                              : AppColors.surface,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: isSelected
                                ? AppColors.primary
                                : AppColors.border,
                            width: isSelected ? 1.5 : 1.0,
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              isSelected
                                  ? Icons.radio_button_checked
                                  : Icons.radio_button_off,
                              color: isSelected
                                  ? AppColors.primary
                                  : AppColors.textMuted,
                              size: 18,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    cond.label,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                    ),
                                  ),
                                  const SizedBox(height: 1),
                                  Text(
                                    cond.description,
                                    style: const TextStyle(
                                      fontSize: 10,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // ==========================================
          // 4. READ-ONLY SHIPPING PACKAGE SUMMARY CARD
          // ==========================================
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.local_shipping_outlined,
                      size: 18,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Thông tin kiện hàng (từ Bước 1)',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${w >= 1 ? '${formatParcelFromBaseInteger(w, 3)} kg ($w g)' : 'Chưa có trọng lượng'} • '
                            '${(l >= 1 && wid >= 1 && h >= 1) ? '$l × $wid × $h cm' : 'Chưa đủ kích thước'} • '
                            'Tháo rời: ${state.canDisassemble ? 'Có' : 'Không'}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textSecondary,
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        side: BorderSide(
                          color: AppColors.primary.withValues(alpha: 0.4),
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: _syncSpecsToDescription,
                      icon: const Icon(
                        Icons.sync_alt_rounded,
                        size: 15,
                        color: AppColors.primary,
                      ),
                      label: const Text(
                        'Đồng bộ vào mô tả',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),

          // Next Step Button
          SlButton(
            text: 'Tiếp Tục: Sang Bước 3 (Xác Nhận Mô Tả)',
            icon: const Icon(
              Icons.arrow_forward_rounded,
              color: Colors.white,
              size: 20,
            ),
            isLoading: state.isLoading,
            onPressed: () => _proceedToStep3(),
          ),
        ],
      ),
    );
  }
}
