import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

/// Shared Vietnamese Dong currency formatter (`1.500.000`) with safe digit-only
/// parsing (`parseVndDigits`) matching Web FE (`1.000đ` – `1.000.000.000đ`).
class VndCurrencyInputFormatter extends TextInputFormatter {
  static final NumberFormat _formatter = NumberFormat.decimalPattern('vi_VN');
  final int maxDigits;

  const VndCurrencyInputFormatter({this.maxDigits = 10});

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    var digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) {
      return const TextEditingValue(
        text: '',
        selection: TextSelection.collapsed(offset: 0),
      );
    }
    if (digits.length > maxDigits) {
      digits = digits.substring(0, maxDigits);
    }
    final value = int.tryParse(digits);
    if (value == null) return oldValue;
    final formatted = _formatter.format(value);
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formatted.length),
    );
  }
}

double parseVndDigits(String raw) {
  final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
  if (digits.isEmpty) return 0.0;
  return double.tryParse(digits) ?? 0.0;
}

String formatVndInput(double amount) {
  if (amount <= 0) return '';
  return NumberFormat.decimalPattern('vi_VN').format(amount.round());
}
