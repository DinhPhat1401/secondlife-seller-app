/// Bidirectional helper to synchronize shipping package specs with listing
/// descriptions (Web FE `CreateListingView.tsx` parity).
library;

class ParsedShippingSpecs {
  final double? weightKg;
  final double? lengthCm;
  final double? widthCm;
  final double? heightCm;
  final bool? canDisassemble;

  const ParsedShippingSpecs({
    this.weightKg,
    this.lengthCm,
    this.widthCm,
    this.heightCm,
    this.canDisassemble,
  });

  bool get hasAny =>
      weightKg != null ||
      lengthCm != null ||
      widthCm != null ||
      heightCm != null ||
      canDisassemble != null;
}

const String kShippingSpecsHeader = '**Thông số kiện hàng giao hàng:**';

double? _parseNumber(String raw) {
  return double.tryParse(raw.trim().replaceAll(',', '.'));
}

/// Converts a single Vietnamese length token (e.g. `1m6`, `1m65`, `40`, `0.5m`,
/// `40cm`, `400mm`) into centimeters.
double? _parseLengthTokenToCm(String raw, {String? fallbackUnit}) {
  final token = raw.trim().toLowerCase();
  if (token.isEmpty) return null;

  // Vietnamese meter shorthand: 1m6 -> 160 cm, 1m65 -> 165 cm, 1m05 -> 105 cm, 2m -> 200 cm
  final vnMeter = RegExp(r'^(\d+)\s*m\s*(\d{1,2})?$').firstMatch(token);
  if (vnMeter != null) {
    final meters = int.tryParse(vnMeter.group(1)!) ?? 0;
    final sub = vnMeter.group(2);
    if (sub == null || sub.isEmpty) {
      return meters * 100.0;
    }
    final cmPart = sub.length == 1 ? int.parse(sub) * 10 : int.parse(sub);
    return meters * 100.0 + cmPart;
  }

  final withUnit = RegExp(
    r'^(\d+(?:[.,]\d+)?)\s*(mm|cm|m)?$',
  ).firstMatch(token);
  if (withUnit != null) {
    final value = _parseNumber(withUnit.group(1)!);
    if (value == null || value <= 0) return null;
    final unit = (withUnit.group(2) ?? fallbackUnit ?? 'cm').toLowerCase();
    switch (unit) {
      case 'm':
        return value * 100.0;
      case 'mm':
        return value / 10.0;
      case 'cm':
      default:
        return value;
    }
  }

  return null;
}

/// Parses weight (kg), dimensions (cm), and disassembly capability from a
/// Vietnamese product description.
ParsedShippingSpecs parseShippingSpecsFromText(String text) {
  if (text.trim().isEmpty) return const ParsedShippingSpecs();

  double? weightKg;
  double? lengthCm;
  double? widthCm;
  double? heightCm;
  bool? canDisassemble;

  // 1. Weight: `5 kg`, `5.5kg`, `5,5 kg`, `3500 g`, `3500 gram`
  final weightRegex = RegExp(
    r'(\d+(?:[.,]\d+)?)\s*(kg|ki[- ]?lô[- ]?gam|kí|ký|gram|gr|g)\b',
    caseSensitive: false,
  );
  final weightMatch = weightRegex.firstMatch(text);
  if (weightMatch != null) {
    final value = _parseNumber(weightMatch.group(1)!);
    final unit = weightMatch.group(2)!.toLowerCase();
    if (value != null && value > 0) {
      if (unit == 'g' || unit == 'gr' || unit == 'gram') {
        weightKg = value / 1000.0;
      } else {
        weightKg = value;
      }
    }
  }

  // 2. Triple dimensions: `40 x 30 x 20 cm`, `1m6 x 0m8 x 0m5`, `40×30×20`
  const tokenPattern = r'(?:\d+\s*m\s*\d{1,2}|\d+(?:[.,]\d+)?\s*(?:mm|cm|m)?)';
  final tripleRegex = RegExp(
    '($tokenPattern)\\s*[x×*]\\s*($tokenPattern)\\s*[x×*]\\s*($tokenPattern)(?:\\s*(mm|cm|m)\\b)?',
    caseSensitive: false,
  );
  final tripleMatch = tripleRegex.firstMatch(text);
  if (tripleMatch != null) {
    final trailingUnit = tripleMatch.group(4)?.toLowerCase();
    lengthCm = _parseLengthTokenToCm(
      tripleMatch.group(1)!,
      fallbackUnit: trailingUnit,
    );
    widthCm = _parseLengthTokenToCm(
      tripleMatch.group(2)!,
      fallbackUnit: trailingUnit,
    );
    heightCm = _parseLengthTokenToCm(
      tripleMatch.group(3)!,
      fallbackUnit: trailingUnit,
    );
  }

  // 3. Labeled individual dimensions: `dài 1m6`, `rộng 60 cm`, `cao 1m65`
  double? matchLabeled(String labels) {
    final regex = RegExp(
      '(?:$labels)\\s*[:=]?\\s*(\\d+\\s*m\\s*\\d{1,2}|\\d+(?:[.,]\\d+)?\\s*(?:mm|cm|m)\\b)',
      caseSensitive: false,
    );
    final match = regex.firstMatch(text);
    if (match == null) return null;
    return _parseLengthTokenToCm(match.group(1)!);
  }

  lengthCm ??= matchLabeled(r'chiều\s*dài|dài');
  widthCm ??= matchLabeled(r'chiều\s*rộng|rộng|ngang|sâu');
  heightCm ??= matchLabeled(r'chiều\s*cao|cao');

  // 4. Standalone Vietnamese meter shorthand (e.g. `tủ lạnh 1m6` or `1m65`)
  if (lengthCm == null && widthCm == null && heightCm == null) {
    final standaloneVnMeter = RegExp(
      r'\b(\d+m\d{1,2})\b',
      caseSensitive: false,
    ).firstMatch(text);
    if (standaloneVnMeter != null) {
      lengthCm = _parseLengthTokenToCm(standaloneVnMeter.group(1)!);
    }
  }

  // 5. Disassembly capability
  final lower = text.toLowerCase();
  if (RegExp(
    r'không\s*(?:thể\s*)?tháo(?:\s*rời)?|nguyên\s*khối',
    caseSensitive: false,
  ).hasMatch(lower)) {
    canDisassemble = false;
  } else if (RegExp(
    r'có\s*thể\s*tháo|tháo\s*rời(?:\s*được)?',
    caseSensitive: false,
  ).hasMatch(lower)) {
    canDisassemble = true;
  }

  return ParsedShippingSpecs(
    weightKg: weightKg,
    lengthCm: lengthCm,
    widthCm: widthCm,
    heightCm: heightCm,
    canDisassemble: canDisassemble,
  );
}

String _formatCompactNumber(double value) {
  if ((value - value.roundToDouble()).abs() < 0.0001) {
    return value.round().toString();
  }
  return value
      .toStringAsFixed(2)
      .replaceFirst(RegExp(r'0+$'), '')
      .replaceFirst(RegExp(r'\.$'), '');
}

/// Appends or replaces the `**Thông số kiện hàng giao hàng:**` section inside
/// [description] idempotently without duplicating the block.
String upsertShippingSpecsInDescription({
  required String description,
  double? weightKg,
  double? lengthCm,
  double? widthCm,
  double? heightCm,
  bool? canDisassemble,
}) {
  final lines = <String>[];

  if (weightKg != null && weightKg > 0) {
    lines.add('- Khối lượng: ${_formatCompactNumber(weightKg)} kg');
  }

  final hasAllDims =
      lengthCm != null &&
      lengthCm > 0 &&
      widthCm != null &&
      widthCm > 0 &&
      heightCm != null &&
      heightCm > 0;
  if (hasAllDims) {
    lines.add(
      '- Kích thước (Dài × Rộng × Cao): '
      '${_formatCompactNumber(lengthCm)} × '
      '${_formatCompactNumber(widthCm)} × '
      '${_formatCompactNumber(heightCm)} cm',
    );
  } else {
    final dimParts = <String>[];
    if (lengthCm != null && lengthCm > 0) {
      dimParts.add('Dài ${_formatCompactNumber(lengthCm)} cm');
    }
    if (widthCm != null && widthCm > 0) {
      dimParts.add('Rộng ${_formatCompactNumber(widthCm)} cm');
    }
    if (heightCm != null && heightCm > 0) {
      dimParts.add('Cao ${_formatCompactNumber(heightCm)} cm');
    }
    if (dimParts.isNotEmpty) {
      lines.add('- Kích thước: ${dimParts.join(' × ')}');
    }
  }

  if (canDisassemble != null) {
    lines.add(
      '- Tháo rời khi vận chuyển: '
      '${canDisassemble ? 'Có (tháo rời được)' : 'Không (nguyên khối)'}',
    );
  }

  if (lines.isEmpty) return description;

  final block = '$kShippingSpecsHeader\n${lines.join('\n')}';

  // Match an existing specs block (header + following bullet lines)
  final existingBlockRegex = RegExp(
    r'\*\*Thông số kiện hàng giao hàng:\*\*(?:\r?\n[ \t]*-[^\r\n]*)*',
  );

  if (existingBlockRegex.hasMatch(description)) {
    return description.replaceFirst(existingBlockRegex, block).trim();
  }

  final trimmed = description.trimRight();
  if (trimmed.isEmpty) return block;
  return '$trimmed\n\n$block';
}
