import 'package:flutter/material.dart';

import '../models/borrow_request.dart';
import '../services/firestore_service.dart';
import '../utils/constants.dart';
import 'rating_stars.dart';
import '../theme.dart';

Future<void> showReviewDialog(
  BuildContext context, {
  required BorrowRequest request,
  required String reviewerId,
  required String reviewerName,
}) async {
  final done = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _ReviewSheet(
      request: request,
      reviewerId: reviewerId,
      reviewerName: reviewerName,
    ),
  );
  if (done == true && context.mounted) {
    showSnack(context, 'ขอบคุณสำหรับรีวิว');
  }
}

class _ReviewSheet extends StatefulWidget {
  final BorrowRequest request;
  final String reviewerId;
  final String reviewerName;

  const _ReviewSheet({
    required this.request,
    required this.reviewerId,
    required this.reviewerName,
  });

  @override
  State<_ReviewSheet> createState() => _ReviewSheetState();
}

class _ReviewSheetState extends State<_ReviewSheet> {
  int _rating = 5;
  final _comment = TextEditingController();
  bool _sending = false;

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _sending = true);
    try {
      await FirestoreService.submitReview(
        request: widget.request,
        reviewerId: widget.reviewerId,
        reviewerName: widget.reviewerName,
        rating: _rating,
        comment: _comment.text.trim(),
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _sending = false);
        showSnack(context, 'ส่งรีวิวไม่สำเร็จ: $e', error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isBorrower = widget.reviewerId == widget.request.borrowerId;
    final targetName = isBorrower
        ? widget.request.ownerName
        : widget.request.borrowerName;
    const labels = ['', 'แย่มาก', 'พอใช้', 'ดี', 'ดีมาก', 'ยอดเยี่ยม'];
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
          children: [
            Text(
              'ให้คะแนน $targetName',
              style: Theme.of(
                context,
              ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            Text(
              isBorrower
                  ? 'ในฐานะเจ้าของ "${widget.request.itemName}"'
                  : 'ในฐานะผู้ยืม "${widget.request.itemName}"',
              style: const TextStyle(color: AppColors.textMuted),
            ),
            const SizedBox(height: 12),
            RatingInput(
              value: _rating,
              onChanged: (v) => setState(() => _rating = v),
            ),
            Text(
              labels[_rating],
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _comment,
              maxLines: 3,
              maxLength: 300,
              decoration: const InputDecoration(
                hintText: 'เล่าประสบการณ์การยืม-คืน (ไม่บังคับ)',
              ),
            ),
            const SizedBox(height: 8),
            FilledButton(
              onPressed: _sending ? null : _submit,
              child: _sending
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('ส่งรีวิว'),
            ),
          ],
        ),
      ),
    );
  }
}
