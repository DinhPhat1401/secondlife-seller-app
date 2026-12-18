import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../domain/post_models.dart';

/// 1:1 Field & Order Parity with Web FE `ValuationEvidenceCard.tsx`:
/// 1. Header: Confidence Level/Score + Pricing Regime badges
/// 2. Abstained (no credit deducted) or Guardrail / Variance notice
/// 3. Data source summary chips (Internal Comparables -> Admin RAG Benchmarks -> Web Grounding)
/// 4. Expandable evidence list with verifiable source details
class ValuationEvidenceCard extends StatefulWidget {
  final AiPriceEstimationModel estimation;

  const ValuationEvidenceCard({super.key, required this.estimation});

  @override
  State<ValuationEvidenceCard> createState() => _ValuationEvidenceCardState();
}

class _ValuationEvidenceCardState extends State<ValuationEvidenceCard> {
  bool _expanded = false;
  final _currency = NumberFormat.currency(
    locale: 'vi_VN',
    symbol: 'đ',
    decimalDigits: 0,
  );

  @override
  Widget build(BuildContext context) {
    final est = widget.estimation;
    if (!est.hasEvidenceMetadata) {
      return const SizedBox.shrink();
    }

    final isAbstained = est.abstained;
    final conf = (est.confidenceLevel ?? '').toUpperCase();
    final Color confBg;
    final Color confFg;
    final Color confBorder;
    if (conf == 'HIGH') {
      confBg = const Color(0xFFD1FAE5);
      confFg = const Color(0xFF065F46);
      confBorder = const Color(0xFFA7F3D0);
    } else if (conf == 'MEDIUM') {
      confBg = const Color(0xFFDBEAFE);
      confFg = const Color(0xFF1E40AF);
      confBorder = const Color(0xFFBFDBFE);
    } else if (conf == 'INSUFFICIENT_DATA') {
      confBg = const Color(0xFFFFE4E6);
      confFg = const Color(0xFF9F1239);
      confBorder = const Color(0xFFFECDD3);
    } else {
      confBg = const Color(0xFFFEF3C7);
      confFg = const Color(0xFF92400E);
      confBorder = const Color(0xFFFDE68A);
    }

    final regime = (est.pricingRegime ?? 'STANDARD_DEPRECIATION').toUpperCase();
    final Color regimeBg;
    final Color regimeFg;
    final Color regimeBorder;
    if (regime == 'APPRECIATING_OR_COLLECTIBLE') {
      regimeBg = const Color(0xFFF3E8FF);
      regimeFg = const Color(0xFF6B21A8);
      regimeBorder = const Color(0xFFE9D5FF);
    } else if (regime == 'MARKET_INDEXED') {
      regimeBg = const Color(0xFFE0F2FE);
      regimeFg = const Color(0xFF075985);
      regimeBorder = const Color(0xFFBAE6FD);
    } else {
      regimeBg = const Color(0xFFF1F5F9);
      regimeFg = const Color(0xFF334155);
      regimeBorder = const Color(0xFFE2E8F0);
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isAbstained ? const Color(0xFFFFF1F2) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isAbstained
              ? const Color(0xFFFECDD3)
              : const Color(0xFFE2E8F0),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 1. Header: Confidence Level/Score + Pricing Regime
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    isAbstained
                        ? Icons.warning_amber_rounded
                        : Icons.verified_user_outlined,
                    size: 16,
                    color: isAbstained
                        ? const Color(0xFFE11D48)
                        : const Color(0xFF059669),
                  ),
                  const SizedBox(width: 6),
                  const Text(
                    'Căn cứ định giá AI',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                ],
              ),
              if (est.confidenceLevel != null)
                _buildPill(
                  'Độ tin cậy: ${est.confidenceLevelLabel}${est.confidenceScore != null ? ' (${est.confidenceScore}/100)' : ''}',
                  confBg,
                  confFg,
                  confBorder,
                ),
              if (est.pricingRegime != null)
                _buildPill(
                  est.pricingRegimeLabel,
                  regimeBg,
                  regimeFg,
                  regimeBorder,
                ),
            ],
          ),
          const SizedBox(height: 8),

          // 2. Abstained Warning OR Guardrail Note
          if (isAbstained)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFFECDD3)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Chưa đủ dữ liệu thị trường đáng tin cậy — Không trừ lượt định giá AI',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF881337),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    (est.guardrailNote != null &&
                            est.guardrailNote!.trim().isNotEmpty)
                        ? est.guardrailNote!.trim()
                        : 'Hệ thống chưa tìm thấy đủ giao dịch hoặc nguồn tham chiếu đáng tin cậy cho sản phẩm này. Vui lòng tự nhập mức giá bán mong muốn.',
                    style: const TextStyle(
                      fontSize: 11,
                      color: Color(0xFF9F1239),
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            )
          else if (est.guardrailNote != null &&
              est.guardrailNote!.trim().isNotEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: const Color(0xFFFFFBEB),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFFDE68A)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(
                    Icons.info_outline_rounded,
                    size: 14,
                    color: Color(0xFFD97706),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      est.guardrailNote!.trim(),
                      style: const TextStyle(
                        fontSize: 11,
                        color: Color(0xFF78350F),
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),

          if (isAbstained ||
              (est.guardrailNote != null &&
                  est.guardrailNote!.trim().isNotEmpty))
            const SizedBox(height: 8),

          // 3. Data Source Summary Chips (Exact Order: Internal -> RAG Benchmark -> Web Grounding)
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              _buildCountChip('Giao dịch nội sàn: ${est.comparableCount}'),
              _buildCountChip('Chuẩn giá hệ thống: ${est.benchmarkCount}'),
              _buildCountChip('Nguồn thị trường web: ${est.webSourceCount}'),
            ],
          ),

          if (est.evidenceSummary != null &&
              est.evidenceSummary!.trim().isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              est.evidenceSummary!.trim(),
              style: const TextStyle(
                fontSize: 11,
                color: Color(0xFF475569),
                height: 1.35,
              ),
            ),
          ],

          // 4. Expandable Evidence List
          if (est.evidences.isNotEmpty) ...[
            const SizedBox(height: 8),
            const Divider(height: 1, color: Color(0xFFE2E8F0)),
            const SizedBox(height: 6),
            InkWell(
              onTap: () => setState(() => _expanded = !_expanded),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        _expanded
                            ? 'Thu gọn danh sách bằng chứng'
                            : 'Xem chi tiết ${est.evidences.length} nguồn dữ liệu tham chiếu',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFFC34C36),
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      _expanded
                          ? Icons.keyboard_arrow_up_rounded
                          : Icons.keyboard_arrow_down_rounded,
                      size: 16,
                      color: const Color(0xFFC34C36),
                    ),
                  ],
                ),
              ),
            ),
            if (_expanded) ...[
              const SizedBox(height: 6),
              ...est.evidences.map(_buildEvidenceRow),
            ],
          ],
        ],
      ),
    );
  }

  Widget _buildPill(String text, Color bg, Color fg, Color border) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: border),
      ),
      child: Text(
        text,
        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }

  Widget _buildCountChip(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: Color(0xFF334155),
        ),
      ),
    );
  }

  Widget _buildEvidenceRow(ValuationEvidenceItemModel ev) {
    String priceText = '—';
    if (ev.priceMin != null &&
        ev.priceMax != null &&
        ev.priceMin != ev.priceMax) {
      priceText =
          '${_currency.format(ev.priceMin)} - ${_currency.format(ev.priceMax)}';
    } else if (ev.referencePrice != null) {
      priceText = _currency.format(ev.referencePrice);
    }

    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 6,
            runSpacing: 4,
            alignment: WrapAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  ev.sourceTierLabel,
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF334155),
                  ),
                ),
              ),
              Text(
                priceText,
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            ev.title,
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: Color(0xFF0F172A),
            ),
          ),
          Text(
            ev.sourceName,
            style: const TextStyle(fontSize: 10.5, color: Color(0xFF64748B)),
          ),
          if (ev.sourceUrl != null && ev.sourceUrl!.trim().isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              ev.sourceUrl!.trim(),
              style: const TextStyle(
                fontSize: 10,
                color: Color(0xFF2563EB),
                decoration: TextDecoration.underline,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ],
      ),
    );
  }
}
