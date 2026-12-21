import 'package:flutter/material.dart';

import '../models/borrow_request.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import '../theme.dart';
import '../utils/constants.dart';

const _ownerReasons = [
  'ผู้ยืมไม่มาตามนัด',
  'ผู้ยืมไม่คืนของตามกำหนด',
  'ได้ของคืนมาแต่เสียหาย',
  'ได้ของคืนมาไม่ครบ',
  'ผู้ยืมไม่ยอมบอกรหัสรับของ',
  'อื่น ๆ',
];

const _borrowerReasons = [
  'เจ้าของไม่มาตามนัด',
  'ของที่ได้รับชำรุดหรือไม่ตรงกับที่ลงไว้',
  'เจ้าของไม่ยอมรับคืนหรือไม่บอกรหัสรับคืน',
  'ถูกเรียกเงินหรือสิ่งตอบแทนเกินที่ตกลง',
  'อื่น ๆ',
];

Future<void> showDisputeSheet(
  BuildContext context,
  BorrowRequest request,
) async {
  final sent = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _DisputeSheet(request: request),
  );
  if (sent == true && context.mounted) {
    showSnack(context, 'ส่งเรื่องถึงผู้ดูแลระบบแล้ว');
  }
}

class _DisputeSheet extends StatefulWidget {
  final BorrowRequest request;
  const _DisputeSheet({required this.request});

  @override
  State<_DisputeSheet> createState() => _DisputeSheetState();
}

class _DisputeSheetState extends State<_DisputeSheet> {
  late final List<String> _reasons;
  late String _reason;
  final _detail = TextEditingController();
  bool _sending = false;

  @override
  void initState() {
    super.initState();
    _reasons = AuthService.uid == widget.request.ownerId
        ? _ownerReasons
        : _borrowerReasons;
    _reason = _reasons.first;
  }

  @override
  void dispose() {
    _detail.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() => _sending = true);
    try {
      await FirestoreService.openDispute(
        widget.request,
        reporterId: AuthService.uid,
        reason: _reason,
        detail: _detail.text.trim(),
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _sending = false);
        showSnack(context, 'ส่งเรื่องไม่สำเร็จ: $e', error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.request;
    final other = AuthService.uid == r.ownerId ? r.borrowerName : r.ownerName;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'แจ้งปัญหาการยืม',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
            ),
            Text(
              '"${r.itemName}" กับ $other',
              style: const TextStyle(color: AppColors.textMuted),
            ),
            const SizedBox(height: 8),
            RadioGroup<String>(
              groupValue: _reason,
              onChanged: (v) => setState(() => _reason = v ?? _reason),
              child: Column(
                children: _reasons
                    .map(
                      (reason) => RadioListTile<String>(
                        contentPadding: EdgeInsets.zero,
                        value: reason,
                        title: Text(reason),
                      ),
                    )
                    .toList(),
              ),
            ),
            TextField(
              controller: _detail,
              maxLines: 4,
              maxLength: 500,
              decoration: const InputDecoration(
                hintText: 'เล่าเหตุการณ์ วันเวลา และสิ่งที่อยากให้ผู้ดูแลช่วย',
              ),
            ),
            const SizedBox(height: 4),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.info.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.info_outline_rounded, color: AppColors.info),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'ผู้ดูแลระบบจะเห็นรายละเอียดคำขอ รูปหลักฐาน และแชทของคำขอนี้ '
                      'เพื่อใช้ตรวจสอบเรื่องนี้เท่านั้น',
                      style: TextStyle(fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: _sending ? null : _send,
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.warning,
                foregroundColor: Colors.white,
              ),
              icon: _sending
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.report_problem_rounded),
              label: const Text('ส่งเรื่องถึงผู้ดูแลระบบ'),
            ),
          ],
        ),
      ),
    );
  }
}
