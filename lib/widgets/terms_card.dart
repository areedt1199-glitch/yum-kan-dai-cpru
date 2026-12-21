import 'package:flutter/material.dart';

import '../models/borrow_terms.dart';
import '../theme.dart';

/// การ์ดแสดงเงื่อนไขการยืม (มูลค่า มัดจำ ระยะเวลา เงื่อนไขเพิ่มเติม)
class TermsCard extends StatelessWidget {
  final BorrowTerms terms;
  final String title;
  final String? footer;

  const TermsCard({
    super.key,
    required this.terms,
    this.title = 'เงื่อนไขการยืม',
    this.footer,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.handshake_outlined, color: AppColors.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            _Row(
              icon: Icons.sell_outlined,
              label: 'มูลค่าของ',
              value: terms.value == 0 ? 'ไม่ระบุ' : formatBaht(terms.value),
            ),
            _Row(
              icon: Icons.payments_outlined,
              label: 'มัดจำเงินสด',
              value: terms.hasDeposit
                  ? '${formatBaht(terms.deposit)} (จ่ายตอนรับของ)'
                  : 'ไม่มี',
              highlight: terms.hasDeposit,
            ),
            _Row(
              icon: Icons.event_available_rounded,
              label: 'ยืมได้นานสุด',
              value: '${terms.maxDays} วัน',
            ),
            if (terms.conditions.isNotEmpty) ...[
              const SizedBox(height: 6),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.surfaceStrong,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(terms.conditions),
              ),
            ],
            if (footer != null) ...[
              const SizedBox(height: 8),
              Text(
                footer!,
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final bool highlight;

  const _Row({
    required this.icon,
    required this.label,
    required this.value,
    this.highlight = false,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppColors.textMuted),
          const SizedBox(width: 8),
          Text(label, style: const TextStyle(color: AppColors.textMuted)),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                color: highlight ? AppColors.warning : null,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
