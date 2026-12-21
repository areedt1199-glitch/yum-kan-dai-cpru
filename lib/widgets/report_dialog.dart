import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import '../utils/constants.dart';
import '../theme.dart';

Future<void> showReportDialog(
  BuildContext context, {
  required String targetId,
  required String targetType,
  required String targetName,
}) async {
  final sent = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _ReportSheet(
      targetId: targetId,
      targetType: targetType,
      targetName: targetName,
    ),
  );
  if (sent == true && context.mounted) {
    showSnack(context, 'ส่งรายงานแล้ว ขอบคุณที่ช่วยดูแลชุมชน');
  }
}

class _ReportSheet extends StatefulWidget {
  final String targetId;
  final String targetType;
  final String targetName;

  const _ReportSheet({
    required this.targetId,
    required this.targetType,
    required this.targetName,
  });

  @override
  State<_ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends State<_ReportSheet> {
  String _reason = kReportReasons.first;
  final _detail = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _detail.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() => _sending = true);
    try {
      await FirestoreService.report(
        reporterId: AuthService.uid,
        targetId: widget.targetId,
        targetType: widget.targetType,
        reason: _reason,
        detail: _detail.text.trim(),
        targetName: widget.targetName,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _sending = false);
        showSnack(context, 'ส่งรายงานไม่สำเร็จ: $e', error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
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
            Text(
              'รายงาน${widget.targetType == 'item' ? 'รายการของ' : 'ผู้ใช้'}',
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600),
            ),
            Text(
              widget.targetName,
              style: const TextStyle(color: AppColors.textMuted),
            ),
            const SizedBox(height: 8),
            RadioGroup<String>(
              groupValue: _reason,
              onChanged: (v) => setState(() => _reason = v ?? _reason),
              child: Column(
                children: kReportReasons
                    .map(
                      (r) => RadioListTile<String>(
                        contentPadding: EdgeInsets.zero,
                        value: r,
                        title: Text(r),
                      ),
                    )
                    .toList(),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _detail,
              maxLines: 3,
              maxLength: 300,
              decoration: const InputDecoration(
                hintText: 'รายละเอียดเพิ่มเติม (ไม่บังคับ)',
              ),
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: _sending ? null : _send,
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFE5484D),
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
                  : const Icon(Icons.flag_rounded),
              label: const Text('ส่งรายงาน'),
            ),
          ],
        ),
      ),
    );
  }
}
