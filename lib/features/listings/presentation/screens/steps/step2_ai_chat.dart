import 'package:flutter/material.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:secondlife_app_seller/core/theme/app_colors.dart';
import 'package:secondlife_app_seller/features/credits/presentation/credit_providers.dart';
import 'package:secondlife_app_seller/features/listings/domain/post_models.dart';
import 'package:secondlife_app_seller/features/listings/domain/shipping_specs_sync.dart';
import 'package:secondlife_app_seller/features/listings/presentation/create_listing_providers.dart';
import 'package:secondlife_app_seller/shared/widgets/sl_button.dart';
import 'package:secondlife_app_seller/shared/widgets/sl_text_field.dart';

class Step2AiChat extends ConsumerStatefulWidget {
  const Step2AiChat({super.key});

  @override
  ConsumerState<Step2AiChat> createState() => _Step2AiChatState();
}

class _Step2AiChatState extends ConsumerState<Step2AiChat> {
  final _chatInputController = TextEditingController();
  final Map<int, TextEditingController> _answerControllers = {};
  final _titleController = TextEditingController();
  final _descController = TextEditingController();

  final _weightController = TextEditingController();
  final _lengthController = TextEditingController();
  final _widthController = TextEditingController();
  final _heightController = TextEditingController();
  String _weightUnit = 'g';
  String _dimensionUnit = 'cm';

  final _chatScrollController = ScrollController();
  bool _previewMarkdown = false;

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

  @override
  void initState() {
    super.initState();
    final state = ref.read(createListingNotifierProvider);
    _titleController.text = state.title;
    _descController.text = state.description;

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
  }

  @override
  void dispose() {
    _chatInputController.dispose();
    for (final controller in _answerControllers.values) {
      controller.dispose();
    }
    _titleController.dispose();
    _descController.dispose();
    _weightController.dispose();
    _lengthController.dispose();
    _widthController.dispose();
    _heightController.dispose();
    _chatScrollController.dispose();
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

  void _syncSpecsToDescription() {
    _syncPackage();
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

  void _extractSpecsFromDescription() {
    final parsed = parseShippingSpecsFromText(_descController.text);
    if (!parsed.hasAny) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Không tìm thấy thông số khối lượng hoặc kích thước trong mô tả.',
          ),
          backgroundColor: AppColors.warning,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    setState(() {
      if (parsed.weightKg != null) {
        final weightGrams = (parsed.weightKg! * 1000).round();
        _weightController.text = _formatInput(
          weightGrams / (_weightUnit == 'kg' ? 1000 : 1),
          _weightUnit == 'kg' ? 3 : 0,
        );
      }
      final factor = _dimensionUnit == 'm' ? 100 : 1;
      final digits = _dimensionUnit == 'm' ? 2 : 0;
      if (parsed.lengthCm != null) {
        _lengthController.text = _formatInput(parsed.lengthCm! / factor, digits);
      }
      if (parsed.widthCm != null) {
        _widthController.text = _formatInput(parsed.widthCm! / factor, digits);
      }
      if (parsed.heightCm != null) {
        _heightController.text = _formatInput(parsed.heightCm! / factor, digits);
      }
    });
    _syncPackage();
    if (parsed.canDisassemble != null) {
      ref
          .read(createListingNotifierProvider.notifier)
          .setCanDisassemble(parsed.canDisassemble!);
    }
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Đã điền thông số kiện hàng từ mô tả sản phẩm.'),
        backgroundColor: AppColors.success,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  String _formatInput(double value, int decimalPlaces) {
    if (decimalPlaces == 0) return value.round().toString();
    return value.toStringAsFixed(decimalPlaces).replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
  }

  String _convertUnitText(
    String text,
    int oldUnitsPerBase,
    int newUnitsPerBase,
    int decimalPlaces,
  ) {
    final value = double.tryParse(text.trim().replaceAll(',', '.'));
    if (value == null) return text;
    return _formatInput(value * oldUnitsPerBase / newUnitsPerBase, decimalPlaces);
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
    ref.read(createListingNotifierProvider.notifier).setPackageUnits(weightUnit: unit);
    _syncPackage();
  }

  void _changeDimensionUnit(String unit) {
    if (unit == _dimensionUnit) return;
    setState(() {
      final oldFactor = _dimensionUnit == 'm' ? 100 : 1;
      final newFactor = unit == 'm' ? 100 : 1;
      final decimalPlaces = unit == 'm' ? 2 : 0;
      _lengthController.text = _convertUnitText(_lengthController.text, oldFactor, newFactor, decimalPlaces);
      _widthController.text = _convertUnitText(_widthController.text, oldFactor, newFactor, decimalPlaces);
      _heightController.text = _convertUnitText(_heightController.text, oldFactor, newFactor, decimalPlaces);
      _dimensionUnit = unit;
    });
    ref.read(createListingNotifierProvider.notifier).setPackageUnits(dimensionUnit: unit);
    _syncPackage();
  }

  Widget _unitPicker({required String value, required List<String> units, required ValueChanged<String> onChanged}) {
    return DropdownButtonHideUnderline(
      child: DropdownButton<String>(
        value: value,
        isDense: true,
        items: units.map((unit) => DropdownMenuItem(value: unit, child: Text(unit))).toList(),
        onChanged: (unit) { if (unit != null) onChanged(unit); },
      ),
    );
  }

  void _sendMessage([String? quickText]) {
    if (ref.read(createListingNotifierProvider).isLoading) return;
    final text = quickText ?? _chatInputController.text;
    if (text.trim().isEmpty) return;

    ref.read(createListingNotifierProvider.notifier).sendAiMessage(text);
    _chatInputController.clear();

    Future.delayed(const Duration(milliseconds: 300), () {
      if (_chatScrollController.hasClients) {
        _chatScrollController.animateTo(
          _chatScrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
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

  void _sendSurveyAnswers(List<String> questions) {
    final answers = <String>[];
    for (final entry in questions.asMap().entries) {
      final answer = _answerController(entry.key).text.trim();
      if (answer.isNotEmpty) {
        answers.add('${_questionLabel(entry.value)}: $answer');
      }
    }
    if (answers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Hãy trả lời ít nhất một câu hỏi trước khi gửi cho AI.',
          ),
        ),
      );
      return;
    }
    _sendMessage('Câu trả lời khảo sát sản phẩm:\n${answers.join('\n')}');
  }

  Widget _buildSurveyQuestions(List<String> questions) {
    if (questions.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Câu hỏi về sản phẩm',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          ...questions.asMap().entries.map((entry) {
            final question = entry.value;
            return Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${entry.key + 1}. ${_questionLabel(question)}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      height: 1.3,
                    ),
                  ),
                  const SizedBox(height: 5),
                  const Text(
                    'Gợi ý nhanh (chạm để trả lời):',
                    style: TextStyle(
                      fontSize: 10,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 5,
                    runSpacing: 2,
                    children: _answerSuggestions(question).map((answer) {
                      final isSelected = _isAnswerSelected(entry.key, answer);
                      return ActionChip(
                        visualDensity: VisualDensity.compact,
                        avatar: Icon(
                          isSelected ? Icons.check_rounded : Icons.add_rounded,
                          size: 13,
                          color: isSelected
                              ? Colors.white
                              : AppColors.primary,
                        ),
                        label: Text(
                          answer,
                          style: TextStyle(
                            fontSize: 10,
                            color: isSelected
                                ? Colors.white
                                : AppColors.textPrimary,
                          ),
                        ),
                        backgroundColor: isSelected
                            ? AppColors.primary
                            : AppColors.primaryLight.withValues(alpha: 0.35),
                        side: BorderSide(
                          color: AppColors.primary.withValues(alpha: 0.25),
                        ),
                        onPressed: () =>
                            _toggleAnswerSuggestion(entry.key, answer),
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: _answerController(entry.key),
                    minLines: 1,
                    maxLines: 3,
                    decoration: InputDecoration(
                      hintText: 'Nhập câu trả lời hoặc chọn gợi ý phía trên',
                      isDense: true,
                      filled: true,
                      fillColor: AppColors.background,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 9,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(9),
                      ),
                    ),
                  ),
                ],
              ),
            );
          }),
          if (questions.isNotEmpty) ...[
            const SizedBox(height: 4),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: ref.read(createListingNotifierProvider).isLoading
                    ? null
                    : () => _sendSurveyAnswers(questions),
                icon: const Icon(Icons.auto_awesome, size: 16),
                label: const Text('Gửi câu trả lời cho AI'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _handleFinalize() async {
    final creditState = ref.read(creditNotifierProvider);
    if (creditState.balance.chatCredits < 1) {
      showDialog(
        context: context,
        builder: (dialogCtx) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: const Row(
            children: [
              Icon(Icons.stars_rounded, color: AppColors.error, size: 28),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Hết lượt AI Chat',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          content: const Text(
            'Bạn đã sử dụng hết số dư AI Chat. Vui lòng nạp thêm lượt để AI hỗ trợ viết bài mô tả hoàn chỉnh.',
            style: TextStyle(fontSize: 13),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(dialogCtx);
                ref.read(createListingNotifierProvider.notifier).skipToSpecs();
              },
              child: const Text(
                'Bỏ qua AI, tự viết',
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
      return;
    }

    final success = await ref
        .read(createListingNotifierProvider.notifier)
        .finalizeDescription();
    if (success && mounted) {
      final updatedState = ref.read(createListingNotifierProvider);
      setState(() {
        _descController.text = updatedState.description;
        if (updatedState.title.isNotEmpty) {
          _titleController.text = updatedState.title;
        }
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

  Future<void> _proceedToStep3() async {
    final notifier = ref.read(createListingNotifierProvider.notifier);
    final trimmedTitle = _titleController.text.trim();
    final trimmedDesc = _descController.text.trim();
    notifier.setTitle(trimmedTitle);
    notifier.setDescription(trimmedDesc);
    _syncPackage();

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
    final messages = state.chatMessages;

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
          // 1. AI CHAT & SURVEY SECTION
          // ==========================================
          Container(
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
                // Card Header
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.primaryLight.withValues(alpha: 0.3),
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(16),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(6),
                        decoration: const BoxDecoration(
                          color: AppColors.primary,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.smart_toy_outlined,
                          color: Colors.white,
                          size: 16,
                        ),
                      ),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Trợ Lý AI Phỏng Vấn (-1 Credit)',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                                color: AppColors.primary,
                              ),
                            ),
                            Text(
                              'Trả lời ngắn để AI tổng hợp thành bài đăng chuẩn SEO.',
                              style: TextStyle(
                                fontSize: 11,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                _buildSurveyQuestions(state.suggestedQuestions),

                // Chat Messages Box
                Container(
                  height: 190,
                  padding: const EdgeInsets.all(12),
                  child: messages.isEmpty
                      ? const Center(
                          child: Text(
                            'Chưa có tin nhắn khảo sát. Bạn có thể tự gõ mô tả bên dưới.',
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.textMuted,
                            ),
                          ),
                        )
                      : ListView.builder(
                          controller: _chatScrollController,
                          itemCount: messages.length,
                          itemBuilder: (context, index) {
                            final msg = messages[index];
                            final isUser = msg.isUser;
                            return Align(
                              alignment: isUser
                                  ? Alignment.centerRight
                                  : Alignment.centerLeft,
                              child: Container(
                                margin: const EdgeInsets.symmetric(vertical: 4),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 8,
                                ),
                                constraints: BoxConstraints(
                                  maxWidth:
                                      MediaQuery.of(context).size.width * 0.78,
                                ),
                                decoration: BoxDecoration(
                                  color: isUser
                                      ? AppColors.primary
                                      : AppColors.background,
                                  borderRadius: BorderRadius.only(
                                    topLeft: const Radius.circular(12),
                                    topRight: const Radius.circular(12),
                                    bottomLeft: Radius.circular(
                                      isUser ? 12 : 2,
                                    ),
                                    bottomRight: Radius.circular(
                                      isUser ? 2 : 12,
                                    ),
                                  ),
                                  border: isUser
                                      ? null
                                      : Border.all(color: AppColors.border),
                                ),
                                child: isUser
                                    ? Text(
                                        msg.content,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: Colors.white,
                                          height: 1.35,
                                        ),
                                      )
                                    : MarkdownBody(
                                        data: msg.content,
                                        shrinkWrap: true,
                                        styleSheet:
                                            MarkdownStyleSheet.fromTheme(
                                              Theme.of(context),
                                            ).copyWith(
                                              p: const TextStyle(
                                                fontSize: 12,
                                                color: AppColors.textPrimary,
                                                height: 1.35,
                                              ),
                                              strong: const TextStyle(
                                                fontSize: 12,
                                                color: AppColors.textPrimary,
                                                fontWeight: FontWeight.bold,
                                              ),
                                            ),
                                      ),
                              ),
                            );
                          },
                        ),
                ),

                // Input Bar
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _chatInputController,
                          style: const TextStyle(fontSize: 12),
                          decoration: InputDecoration(
                            hintText:
                                'Gõ trả lời (VD: Máy chạy êm, nguyên zin, đủ phụ kiện)...',
                            hintStyle: const TextStyle(
                              fontSize: 11,
                              color: AppColors.textMuted,
                            ),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            filled: true,
                            fillColor: AppColors.background,
                            isDense: true,
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(20),
                              borderSide: BorderSide.none,
                            ),
                          ),
                          onSubmitted: (_) => _sendMessage(),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        style: IconButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.all(8),
                          minimumSize: Size.zero,
                        ),
                        icon: const Icon(Icons.send_rounded, size: 16),
                        onPressed:
                            (state.isLoading || state.aiSessionId == null)
                            ? null
                            : () => _sendMessage(),
                      ),
                    ],
                  ),
                ),

                // Trigger Finalize Button (stacked for clean 360px mobile layout)
                Padding(
                  padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (state.aiSessionId != null &&
                          state.aiSessionId!.isNotEmpty) ...[
                        SlButton(
                          text: 'Hoàn Tất & Sinh Mô Tả AI (-1 Credit)',
                          isLoading: state.isLoading,
                          onPressed: () => _handleFinalize(),
                        ),
                        const SizedBox(height: 8),
                      ],
                      OutlinedButton(
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        onPressed: state.isLoading
                            ? null
                            : () {
                                ref
                                    .read(
                                      createListingNotifierProvider.notifier,
                                    )
                                    .skipToSpecs();
                                final s = ref.read(
                                  createListingNotifierProvider,
                                );
                                setState(() {
                                  _descController.text = s.description;
                                  if (s.title.isNotEmpty) {
                                    _titleController.text = s.title;
                                  }
                                });
                              },
                        child: const Text(
                          'Bỏ qua AI • Tạo khung mô tả mẫu',
                          style: TextStyle(fontSize: 12),
                        ),
                      ),
                    ],
                  ),
                ),
                if (state.errorMessage != null &&
                    state.errorMessage!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(10, 0, 10, 10),
                    child: Container(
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
          // 3. SHIPPING PACKAGE (LALAMOVE)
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
                Row(
                  children: const [
                    Icon(
                      Icons.local_shipping_outlined,
                      size: 18,
                      color: AppColors.primary,
                    ),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Thông Số Đóng Gói Kiện Hàng (Bắt buộc)',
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
                  'Hệ thống tự động liên kết cước phí vận chuyển Lalamove / GHN dựa trên số liệu này.',
                  style: TextStyle(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 10),

                // Presets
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
                            child: Text('Đơn vị khối lượng', style: TextStyle(fontSize: 11)),
                          ),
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
                            child: Text('Đơn vị kích thước', style: TextStyle(fontSize: 11)),
                          ),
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

                // Weight & Dimensions Inputs
                Row(
                  children: [
                    Expanded(
                      child: SlTextField(
                        label: 'Trọng lượng ($_weightUnit) *',
                        hint: _weightUnit == 'kg' ? 'VD: 3.5' : 'VD: 3500',
                        controller: _weightController,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        onChanged: (_) => _syncPackage(),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SlTextField(
                        label: 'Chiều dài ($_dimensionUnit) *',
                        hint: _dimensionUnit == 'm' ? 'VD: 0.35' : 'VD: 35',
                        controller: _lengthController,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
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
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        onChanged: (_) => _syncPackage(),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: SlTextField(
                        label: 'Chiều cao ($_dimensionUnit) *',
                        hint: _dimensionUnit == 'm' ? 'VD: 0.20' : 'VD: 20',
                        controller: _heightController,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        onChanged: (_) => _syncPackage(),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Disassembly option (Web FE parity: canDisassemble)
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

                // Bidirectional Shipping Specs <-> Description Sync actions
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
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        side: const BorderSide(color: AppColors.border),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      onPressed: _extractSpecsFromDescription,
                      icon: const Icon(
                        Icons.download_outlined,
                        size: 15,
                        color: AppColors.textPrimary,
                      ),
                      label: const Text(
                        'Lấy từ mô tả',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Dynamic Lalamove Vehicle validation warning (hide green banner when a vehicle fits)
                Builder(
                  builder: (_) {
                    final catalog = state.vehicleCatalog;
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
                    final badgeColor = isError ? AppColors.error : AppColors.warning;
                    final badgeBg = isError ? AppColors.errorLight : AppColors.warningLight;
                    final message = state.isLengthLessThanWidth
                        ? 'Chiều dài phải lớn hơn hoặc bằng chiều rộng (Dài ≥ Rộng).'
                        : invalidDims
                        ? 'Vui lòng nhập đầy đủ khối lượng (≥ 1g) và Dài/Rộng/Cao (≥ ${catalog?.minDimensionCm ?? 1} cm).'
                        : noVehicleFits
                        ? 'Kiện hàng (${(w / 1000).toStringAsFixed(1)} kg, $l×$wid×$h cm) vượt giới hạn các phương tiện Lalamove hỗ trợ.'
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
