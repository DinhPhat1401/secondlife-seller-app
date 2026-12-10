import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Pure-Dart ISO/IEC 18004 QR Code matrix generator (Versions 1–6, EC Level M, Byte mode).
/// Supports UTF-8 strings up to 106 bytes with zero external dependencies.
class QrMatrix {
  final int version;
  final int size;
  final List<List<bool>> modules;

  const QrMatrix({
    required this.version,
    required this.size,
    required this.modules,
  });

  static const List<({int total, int ecPerBlock, int blocks, List<int> align})>
  _versionSpecs = [
    // Version 1 (21x21)
    (total: 26, ecPerBlock: 10, blocks: 1, align: []),
    // Version 2 (25x25)
    (total: 44, ecPerBlock: 16, blocks: 1, align: [6, 18]),
    // Version 3 (29x29)
    (total: 70, ecPerBlock: 26, blocks: 1, align: [6, 22]),
    // Version 4 (33x33)
    (total: 100, ecPerBlock: 18, blocks: 2, align: [6, 26]),
    // Version 5 (37x37)
    (total: 134, ecPerBlock: 24, blocks: 2, align: [6, 30]),
    // Version 6 (41x41)
    (total: 172, ecPerBlock: 16, blocks: 4, align: [6, 34]),
  ];

  factory QrMatrix.encode(String text) {
    final bytes = utf8.encode(text);
    int? chosenVersion;
    for (var i = 0; i < _versionSpecs.length; i++) {
      final spec = _versionSpecs[i];
      final dataCapacity = spec.total - spec.ecPerBlock * spec.blocks;
      // Byte mode header: 4 bits mode + 8 bits length = 12 bits; terminator <= 4 bits -> 2 bytes overhead
      if (bytes.length + 2 <= dataCapacity) {
        chosenVersion = i + 1;
        break;
      }
    }
    if (chosenVersion == null) {
      throw ArgumentError(
        'QR payload too long (${bytes.length} bytes, max 106 bytes).',
      );
    }

    final spec = _versionSpecs[chosenVersion - 1];
    final dataCodewords = spec.total - spec.ecPerBlock * spec.blocks;
    final data = _buildDataCodewords(bytes, dataCodewords);
    final allCodewords = _addEccAndInterleave(
      data,
      blocks: spec.blocks,
      ecPerBlock: spec.ecPerBlock,
    );

    final size = 17 + 4 * chosenVersion;
    final isFunction = List.generate(size, (_) => List.filled(size, false));
    final baseModules = List.generate(size, (_) => List.filled(size, false));

    _drawFunctionPatterns(
      modules: baseModules,
      isFunction: isFunction,
      size: size,
      alignCenters: spec.align,
    );
    _drawCodewords(
      modules: baseModules,
      isFunction: isFunction,
      size: size,
      codewords: allCodewords,
    );

    List<List<bool>>? bestModules;
    var bestPenalty = 1 << 30;
    for (var mask = 0; mask < 8; mask++) {
      final candidate = List.generate(
        size,
        (r) => List<bool>.from(baseModules[r]),
      );
      _applyMask(candidate, isFunction, size, mask);
      _drawFormatBits(candidate, size, mask);
      final penalty = _computePenalty(candidate, size);
      if (penalty < bestPenalty) {
        bestPenalty = penalty;
        bestModules = candidate;
      }
    }

    return QrMatrix(
      version: chosenVersion,
      size: size,
      modules: bestModules!,
    );
  }

  static List<int> _buildDataCodewords(List<int> payload, int capacity) {
    final bits = <int>[];
    void appendBits(int val, int len) {
      for (var i = len - 1; i >= 0; i--) {
        bits.add((val >> i) & 1);
      }
    }

    // Mode indicator: Byte mode (0100)
    appendBits(0x4, 4);
    // Character count indicator (8 bits for versions 1-9)
    appendBits(payload.length, 8);
    for (final b in payload) {
      appendBits(b, 8);
    }

    final capacityBits = capacity * 8;
    final terminatorLen = math.min(4, capacityBits - bits.length);
    appendBits(0, terminatorLen);
    while (bits.length % 8 != 0) {
      bits.add(0);
    }

    final codewords = <int>[];
    for (var i = 0; i < bits.length; i += 8) {
      var byte = 0;
      for (var j = 0; j < 8; j++) {
        byte = (byte << 1) | bits[i + j];
      }
      codewords.add(byte);
    }

    const padBytes = [0xEC, 0x11];
    var padIndex = 0;
    while (codewords.length < capacity) {
      codewords.add(padBytes[padIndex % 2]);
      padIndex++;
    }
    return codewords;
  }

  static int _gfMultiply(int x, int y) {
    var z = 0;
    for (var i = 7; i >= 0; i--) {
      z = (z << 1) ^ ((z >> 7) * 0x11D);
      z ^= ((y >> i) & 1) * x;
    }
    return z;
  }

  static List<int> _rsDivisor(int degree) {
    final result = List<int>.filled(degree, 0);
    result[degree - 1] = 1;
    var root = 1;
    for (var i = 0; i < degree; i++) {
      for (var j = 0; j < degree; j++) {
        result[j] = _gfMultiply(result[j], root);
        if (j + 1 < degree) {
          result[j] ^= result[j + 1];
        }
      }
      root = _gfMultiply(root, 0x02);
    }
    return result;
  }

  static List<int> _rsRemainder(List<int> data, List<int> divisor) {
    final result = List<int>.filled(divisor.length, 0);
    for (final b in data) {
      final factor = b ^ result[0];
      for (var i = 0; i < result.length - 1; i++) {
        result[i] = result[i + 1];
      }
      result[result.length - 1] = 0;
      for (var i = 0; i < divisor.length; i++) {
        result[i] ^= _gfMultiply(divisor[i], factor);
      }
    }
    return result;
  }

  static List<int> _addEccAndInterleave(
    List<int> data, {
    required int blocks,
    required int ecPerBlock,
  }) {
    final blockLen = data.length ~/ blocks;
    final divisor = _rsDivisor(ecPerBlock);
    final dataBlocks = <List<int>>[];
    final ecBlocks = <List<int>>[];

    for (var b = 0; b < blocks; b++) {
      final slice = data.sublist(b * blockLen, (b + 1) * blockLen);
      dataBlocks.add(slice);
      ecBlocks.add(_rsRemainder(slice, divisor));
    }

    final result = <int>[];
    for (var i = 0; i < blockLen; i++) {
      for (final block in dataBlocks) {
        result.add(block[i]);
      }
    }
    for (var i = 0; i < ecPerBlock; i++) {
      for (final ec in ecBlocks) {
        result.add(ec[i]);
      }
    }
    return result;
  }

  static void _setFunction(
    List<List<bool>> modules,
    List<List<bool>> isFunction,
    int r,
    int c,
    bool dark,
  ) {
    modules[r][c] = dark;
    isFunction[r][c] = true;
  }

  static void _drawFinderPattern(
    List<List<bool>> modules,
    List<List<bool>> isFunction,
    int size,
    int centerR,
    int centerC,
  ) {
    for (var dy = -4; dy <= 4; dy++) {
      for (var dx = -4; dx <= 4; dx++) {
        final r = centerR + dy;
        final c = centerC + dx;
        if (r < 0 || r >= size || c < 0 || c >= size) continue;
        final dist = math.max(dx.abs(), dy.abs());
        final dark = dist != 2 && dist != 4;
        _setFunction(modules, isFunction, r, c, dark);
      }
    }
  }

  static void _drawAlignmentPattern(
    List<List<bool>> modules,
    List<List<bool>> isFunction,
    int centerR,
    int centerC,
  ) {
    for (var dy = -2; dy <= 2; dy++) {
      for (var dx = -2; dx <= 2; dx++) {
        final dist = math.max(dx.abs(), dy.abs());
        _setFunction(
          modules,
          isFunction,
          centerR + dy,
          centerC + dx,
          dist != 1,
        );
      }
    }
  }

  static void _drawFunctionPatterns({
    required List<List<bool>> modules,
    required List<List<bool>> isFunction,
    required int size,
    required List<int> alignCenters,
  }) {
    // Timing patterns
    for (var i = 0; i < size; i++) {
      _setFunction(modules, isFunction, 6, i, i.isEven);
      _setFunction(modules, isFunction, i, 6, i.isEven);
    }

    // 3 Finder patterns + separators
    _drawFinderPattern(modules, isFunction, size, 3, 3);
    _drawFinderPattern(modules, isFunction, size, 3, size - 4);
    _drawFinderPattern(modules, isFunction, size, size - 4, 3);

    // Alignment patterns (skip corners occupied by finders)
    final n = alignCenters.length;
    for (var i = 0; i < n; i++) {
      for (var j = 0; j < n; j++) {
        final isTopLeft = i == 0 && j == 0;
        final isTopRight = i == 0 && j == n - 1;
        final isBottomLeft = i == n - 1 && j == 0;
        if (isTopLeft || isTopRight || isBottomLeft) continue;
        _drawAlignmentPattern(
          modules,
          isFunction,
          alignCenters[i],
          alignCenters[j],
        );
      }
    }

    // Reserve format info bits & dark module
    for (var i = 0; i <= 5; i++) {
      _setFunction(modules, isFunction, 8, i, false);
      _setFunction(modules, isFunction, i, 8, false);
    }
    _setFunction(modules, isFunction, 8, 7, false);
    _setFunction(modules, isFunction, 8, 8, false);
    _setFunction(modules, isFunction, 7, 8, false);
    for (var i = 0; i < 8; i++) {
      _setFunction(modules, isFunction, 8, size - 1 - i, false);
    }
    for (var i = 0; i < 7; i++) {
      _setFunction(modules, isFunction, size - 1 - i, 8, false);
    }
    // Always-dark module
    _setFunction(modules, isFunction, size - 8, 8, true);
  }

  static void _drawFormatBits(List<List<bool>> modules, int size, int mask) {
    // EC Level M = 0b00
    const ecBits = 0;
    final data = (ecBits << 3) | mask;
    var rem = data << 10;
    for (var i = 4; i >= 0; i--) {
      if (((rem >> (i + 10)) & 1) != 0) {
        rem ^= 0x537 << i;
      }
    }
    final bits = ((data << 10) | rem) ^ 0x5412;

    bool bitAt(int idx) => ((bits >> idx) & 1) != 0;

    // First copy around top-left finder
    for (var i = 0; i <= 5; i++) {
      modules[8][i] = bitAt(14 - i);
    }
    modules[8][7] = bitAt(8);
    modules[8][8] = bitAt(7);
    modules[7][8] = bitAt(6);
    for (var i = 0; i <= 5; i++) {
      modules[5 - i][8] = bitAt(5 - i);
    }

    // Second copy along bottom-left & top-right
    for (var i = 0; i < 7; i++) {
      modules[size - 1 - i][8] = bitAt(14 - i);
    }
    for (var i = 0; i < 8; i++) {
      modules[8][size - 8 + i] = bitAt(7 - i);
    }
    modules[size - 8][8] = true;
  }

  static void _drawCodewords({
    required List<List<bool>> modules,
    required List<List<bool>> isFunction,
    required int size,
    required List<int> codewords,
  }) {
    var bitIndex = 0;
    final totalBits = codewords.length * 8;
    var upward = true;

    for (var right = size - 1; right >= 1; right -= 2) {
      if (right == 6) right = 5;
      for (var vert = 0; vert < size; vert++) {
        final r = upward ? (size - 1 - vert) : vert;
        for (var j = 0; j < 2; j++) {
          final c = right - j;
          if (isFunction[r][c]) continue;
          var dark = false;
          if (bitIndex < totalBits) {
            dark = ((codewords[bitIndex >> 3] >> (7 - (bitIndex & 7))) & 1) != 0;
            bitIndex++;
          }
          modules[r][c] = dark;
        }
      }
      upward = !upward;
    }
  }

  static void _applyMask(
    List<List<bool>> modules,
    List<List<bool>> isFunction,
    int size,
    int mask,
  ) {
    for (var r = 0; r < size; r++) {
      for (var c = 0; c < size; c++) {
        if (isFunction[r][c]) continue;
        final invert = switch (mask) {
          0 => (r + c) % 2 == 0,
          1 => r % 2 == 0,
          2 => c % 3 == 0,
          3 => (r + c) % 3 == 0,
          4 => (r ~/ 2 + c ~/ 3) % 2 == 0,
          5 => ((r * c) % 2) + ((r * c) % 3) == 0,
          6 => (((r * c) % 2) + ((r * c) % 3)) % 2 == 0,
          7 => (((r + c) % 2) + ((r * c) % 3)) % 2 == 0,
          _ => false,
        };
        if (invert) {
          modules[r][c] = !modules[r][c];
        }
      }
    }
  }

  static int _computePenalty(List<List<bool>> modules, int size) {
    var penalty = 0;
    // Rule 1: Runs of >= 5 same-color modules in rows & cols
    for (var r = 0; r < size; r++) {
      var runColor = modules[r][0];
      var runLen = 1;
      for (var c = 1; c < size; c++) {
        if (modules[r][c] == runColor) {
          runLen++;
        } else {
          if (runLen >= 5) penalty += 3 + (runLen - 5);
          runColor = modules[r][c];
          runLen = 1;
        }
      }
      if (runLen >= 5) penalty += 3 + (runLen - 5);
    }
    for (var c = 0; c < size; c++) {
      var runColor = modules[0][c];
      var runLen = 1;
      for (var r = 1; r < size; r++) {
        if (modules[r][c] == runColor) {
          runLen++;
        } else {
          if (runLen >= 5) penalty += 3 + (runLen - 5);
          runColor = modules[r][c];
          runLen = 1;
        }
      }
      if (runLen >= 5) penalty += 3 + (runLen - 5);
    }
    // Rule 2: 2x2 blocks of same color
    for (var r = 0; r < size - 1; r++) {
      for (var c = 0; c < size - 1; c++) {
        final color = modules[r][c];
        if (color == modules[r][c + 1] &&
            color == modules[r + 1][c] &&
            color == modules[r + 1][c + 1]) {
          penalty += 3;
        }
      }
    }
    // Rule 4: Dark/light balance
    var darkCount = 0;
    for (var r = 0; r < size; r++) {
      for (var c = 0; c < size; c++) {
        if (modules[r][c]) darkCount++;
      }
    }
    final total = size * size;
    final k = ((darkCount * 20 - total * 10).abs() / total).floor();
    penalty += k * 10;
    return penalty;
  }
}

/// Renders a crisp, scannable ISO/IEC 18004 QR Code with quiet zone.
class SlQrCode extends StatelessWidget {
  final String data;
  final double size;
  final Color foregroundColor;
  final Color backgroundColor;

  const SlQrCode({
    super.key,
    required this.data,
    this.size = 180,
    this.foregroundColor = Colors.black,
    this.backgroundColor = Colors.white,
  });

  @override
  Widget build(BuildContext context) {
    final trimmed = data.trim();
    if (trimmed.isEmpty) {
      return SizedBox(width: size, height: size);
    }
    final QrMatrix matrix;
    try {
      matrix = QrMatrix.encode(trimmed);
    } on ArgumentError {
      return Container(
        width: size,
        height: size,
        padding: const EdgeInsets.all(12),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: backgroundColor,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: const Text(
          'Mã QR quá dài để hiển thị',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
        ),
      );
    }
    return Container(
      width: size,
      height: size,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: CustomPaint(
        painter: _QrCodePainter(
          data: trimmed,
          matrix: matrix,
          foregroundColor: foregroundColor,
          backgroundColor: backgroundColor,
        ),
      ),
    );
  }
}

class _QrCodePainter extends CustomPainter {
  final String data;
  final QrMatrix matrix;
  final Color foregroundColor;
  final Color backgroundColor;

  _QrCodePainter({
    required this.data,
    required this.matrix,
    required this.foregroundColor,
    required this.backgroundColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final bgPaint = Paint()..color = backgroundColor;
    canvas.drawRect(Offset.zero & size, bgPaint);

    final fgPaint = Paint()..color = foregroundColor;
    const quietZone = 2;
    final totalModules = matrix.size + quietZone * 2;
    final cellSize = math.min(size.width, size.height) / totalModules;
    final offsetX = (size.width - cellSize * totalModules) / 2;
    final offsetY = (size.height - cellSize * totalModules) / 2;

    for (var r = 0; r < matrix.size; r++) {
      for (var c = 0; c < matrix.size; c++) {
        if (!matrix.modules[r][c]) continue;
        canvas.drawRect(
          Rect.fromLTWH(
            offsetX + (c + quietZone) * cellSize,
            offsetY + (r + quietZone) * cellSize,
            cellSize + 0.25,
            cellSize + 0.25,
          ),
          fgPaint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _QrCodePainter oldDelegate) {
    return oldDelegate.data != data ||
        oldDelegate.matrix.size != matrix.size ||
        oldDelegate.foregroundColor != foregroundColor ||
        oldDelegate.backgroundColor != backgroundColor;
  }
}
