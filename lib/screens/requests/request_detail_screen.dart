import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../models/borrow_request.dart';
import '../../models/request_photo.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_service.dart';
import '../../services/image_service.dart';
import '../../theme.dart';
import '../../utils/constants.dart';
import '../../widgets/base64_image.dart';
import '../../widgets/code_widgets.dart';
import '../../widgets/dispute_sheet.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/report_dialog.dart';
import '../../widgets/review_dialog.dart';
import '../../widgets/status_chip.dart';
import '../items/item_detail_screen.dart';
import '../profile/user_profile_screen.dart';
import 'chat_screen.dart';
import '../../widgets/terms_card.dart';
import '../../widgets/verify_email.dart';
import '../../widgets/user_avatar.dart';
import '../../widgets/rating_stars.dart';
import '../../models/app_user.dart';

class RequestDetailScreen extends StatefulWidget {
  final String requestId;
  const RequestDetailScreen({super.key, required this.requestId});

  @override
  State<RequestDetailScreen> createState() => _RequestDetailScreenState();
}

class _RequestDetailScreenState extends State<RequestDetailScreen> {
  late final Stream<BorrowRequest?> _stream;
  late final Stream<Map<String, RequestPhoto>> _photos;

  /// รูปที่ถ่ายแล้วแต่กรอกรหัสผิด เก็บไว้ใช้ซ้ำโดยไม่ต้องถ่ายใหม่
  final Map<String, String> _retryPhotos = {};
  bool _busy = false;

  String get _uid => AuthService.uid;

  @override
  void initState() {
    super.initState();
    _stream = FirestoreService.requestStream(widget.requestId);
    _photos = FirestoreService.photosStream(widget.requestId);
  }

  Future<void> _run(Future<void> Function() action, String success) async {
    setState(() => _busy = true);
    try {
      await action();
      if (mounted) showSnack(context, success);
    } catch (e) {
      if (mounted) showSnack(context, 'ทำรายการไม่สำเร็จ: $e', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  bool _isDenied(Object e) =>
      e is FirebaseException && e.code == 'permission-denied';

  Future<void> _approve(BorrowRequest r) async {
    final ok = await confirmDialog(
      context,
      title: 'อนุมัติคำขอยืม?',
      message:
          'คำขอยืมของชิ้นนี้จากคนอื่นที่รออยู่จะถูกปฏิเสธอัตโนมัติ '
          'หลังอนุมัติจะคุยนัดรับของกับผู้ยืมในแชทได้',
      confirmText: 'อนุมัติ',
    );
    if (ok) {
      await _run(
        () => FirestoreService.approveRequest(r),
        'อนุมัติแล้ว คุยนัดส่งมอบกับผู้ยืมในแชทได้เลย',
      );
    }
  }

  Future<void> _reject(BorrowRequest r) async {
    final ok = await confirmDialog(
      context,
      title: r.status == RequestStatus.approved
          ? 'ยกเลิกการอนุมัติ?'
          : 'ปฏิเสธคำขอยืม?',
      message: 'ผู้ยืมจะได้รับแจ้งว่าคำขอถูกปฏิเสธ',
      confirmText: 'ปฏิเสธ',
      danger: true,
    );
    if (ok) {
      await _run(() => FirestoreService.rejectRequest(r), 'ปฏิเสธคำขอแล้ว');
    }
  }

  Future<void> _cancel(BorrowRequest r) async {
    final ok = await confirmDialog(
      context,
      title: 'ยกเลิกคำขอยืม?',
      message: 'คำขอนี้จะถูกลบออก',
      confirmText: 'ยกเลิกคำขอ',
      danger: true,
    );
    if (!ok) return;
    setState(() => _busy = true);
    try {
      await FirestoreService.cancelRequest(r);
      if (mounted) {
        Navigator.pop(context);
        showSnack(context, 'ยกเลิกคำขอแล้ว');
      }
    } catch (e) {
      if (mounted) {
        setState(() => _busy = false);
        showSnack(context, 'ยกเลิกไม่สำเร็จ: $e', error: true);
      }
    }
  }

  Future<String?> _capture(String slot, String title) async {
    final kept = _retryPhotos[slot];
    if (kept != null) return kept;
    final ok = await confirmDialog(
      context,
      title: title,
      message:
          'ถ่ายให้เห็นสภาพของชัดเจน รูปนี้เป็นหลักฐานของทั้งสองฝ่าย '
          'และแก้ไขหรือลบภายหลังไม่ได้',
      confirmText: 'เปิดกล้อง',
    );
    if (!ok) return null;
    try {
      return await ImageService.pickAndCompress(ImageSource.camera);
    } catch (e) {
      if (mounted) showSnack(context, 'ถ่ายรูปไม่สำเร็จ: $e', error: true);
      return null;
    }
  }

  /// ขั้นตอนที่ต้องใช้รหัสจากอีกฝ่าย + รูปถ่าย (ส่งมอบ / คืนของ)
  Future<void> _codeStep({
    required String slot,
    required String codeTitle,
    required String codeMessage,
    required String photoTitle,
    required String success,
    required String wrongCode,
    required Future<void> Function(String code, String photo) submit,
  }) async {
    final code = await showCodeEntryDialog(
      context,
      title: codeTitle,
      message: codeMessage,
    );
    if (code == null || !mounted) return;
    final photo = await _capture(slot, photoTitle);
    if (photo == null || !mounted) return;
    setState(() => _busy = true);
    try {
      await submit(code, photo);
      _retryPhotos.remove(slot);
      if (mounted) showSnack(context, success);
    } catch (e) {
      if (_isDenied(e)) {
        _retryPhotos[slot] = photo;
        if (mounted) showSnack(context, wrongCode, error: true);
      } else if (mounted) {
        showSnack(context, 'ทำรายการไม่สำเร็จ: $e', error: true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _handover(BorrowRequest r) => _codeStep(
    slot: PhotoSlot.handoverOwner,
    codeTitle: 'กรอกรหัสรับของจากผู้ยืม',
    codeMessage:
        'ให้ผู้ยืมเปิดหน้าคำขอนี้แล้วบอกรหัส 6 หลัก '
        'ส่งของให้ผู้ยืมหลังกรอกรหัสสำเร็จแล้วเท่านั้น',
    photoTitle: 'ถ่ายรูปสภาพของตอนส่งมอบ',
    success: 'ส่งมอบเรียบร้อย เริ่มนับเวลายืมแล้ว',
    wrongCode:
        'รหัสไม่ถูกต้อง ให้ผู้ยืมเปิดหน้าคำขอในแอพแล้วตรวจรหัสอีกครั้ง '
        '(ไม่ต้องถ่ายรูปใหม่)',
    submit: (code, photo) =>
        FirestoreService.confirmHandover(r, _uid, code, photo),
  );

  Future<void> _returnWithCode(BorrowRequest r) => _codeStep(
    slot: PhotoSlot.returnBorrower,
    codeTitle: 'กรอกรหัสรับคืนจากเจ้าของ',
    codeMessage:
        'คืนของและให้เจ้าของตรวจสภาพก่อน แล้วขอรหัส 6 หลักจากเจ้าของมากรอก '
        'ระบบจะบันทึกเวลาคืนเป็นตอนนี้',
    photoTitle: 'ถ่ายรูปสภาพของตอนคืน',
    success: 'คืนของเรียบร้อย ขอบคุณที่คืนตามนัด',
    wrongCode:
        'รหัสไม่ถูกต้อง ให้เจ้าของเปิดหน้าคำขอในแอพแล้วตรวจรหัสอีกครั้ง '
        '(ไม่ต้องถ่ายรูปใหม่)',
    submit: (code, photo) =>
        FirestoreService.completeReturn(r, _uid, photo, code: code),
  );

  Future<void> _ownerReturn(BorrowRequest r) async {
    final ok = await confirmDialog(
      context,
      title: 'ยืนยันรับคืนเอง?',
      message:
          'ใช้เมื่อได้รับของคืนแล้ว แต่ผู้ยืมกรอกรหัสในแอพไม่ได้ '
          'ระบบจะบันทึกเวลาคืนเป็นตอนนี้',
      confirmText: 'ได้รับของคืนแล้ว',
    );
    if (!ok || !mounted) return;
    final photo = await _capture(
      PhotoSlot.returnOwner,
      'ถ่ายรูปสภาพของที่ได้รับคืน',
    );
    if (photo == null || !mounted) return;
    await _run(
      () => FirestoreService.completeReturn(r, _uid, photo),
      'บันทึกการรับคืนเรียบร้อย',
    );
  }

  Future<void> _addPhoto(BorrowRequest r, String slot, String title) async {
    final photo = await _capture(slot, title);
    if (photo == null || !mounted) return;
    await _run(
      () => FirestoreService.addPhoto(r.id, slot, _uid, photo),
      'บันทึกรูปแล้ว',
    );
  }

  Future<void> _review(BorrowRequest r) async {
    final me = await FirestoreService.getUser(_uid);
    if (!mounted) return;
    await showReviewDialog(
      context,
      request: r,
      reviewerId: me.id,
      reviewerName: me.name,
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<BorrowRequest?>(
      stream: _stream,
      builder: (context, snap) {
        if (snap.hasError) {
          return Scaffold(
            appBar: AppBar(),
            body: ErrorView(error: snap.error),
          );
        }
        if (snap.connectionState == ConnectionState.waiting) {
          return Scaffold(appBar: AppBar(), body: const LoadingView());
        }
        final r = snap.data;
        if (r == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const EmptyState(
              icon: Icons.inbox_outlined,
              title: 'ไม่พบคำขอนี้',
            ),
          );
        }
        final isOwner = r.ownerId == _uid;
        final isBorrower = r.borrowerId == _uid;
        final observer = !isOwner && !isBorrower;
        final otherId = isOwner ? r.borrowerId : r.ownerId;
        final otherName = isOwner ? r.borrowerName : r.ownerName;
        return Scaffold(
          appBar: AppBar(
            title: const Text('รายละเอียดคำขอ'),
            actions: [
              if (!observer)
                IconButton(
                  tooltip: 'รายงานผู้ใช้',
                  icon: const Icon(Icons.flag_outlined),
                  onPressed: () => showReportDialog(
                    context,
                    targetId: otherId,
                    targetType: 'user',
                    targetName: otherName,
                  ),
                ),
            ],
          ),
          body: StreamBuilder<Map<String, RequestPhoto>>(
            stream: _photos,
            builder: (context, ps) {
              final photos = ps.data ?? const <String, RequestPhoto>{};
              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _InfoCard(request: r, isOwner: isOwner, observer: observer),
                  if (isOwner &&
                      (r.status == RequestStatus.pending ||
                          r.status == RequestStatus.approved)) ...[
                    const SizedBox(height: 12),
                    _BorrowerTrust(userId: r.borrowerId),
                  ],
                  if (r.terms != null) ...[
                    const SizedBox(height: 12),
                    TermsCard(
                      terms: r.terms!,
                      title: 'ข้อตกลงที่ผู้ยืมยอมรับแล้ว',
                      footer: r.termsAcceptedAt == null
                          ? null
                          : 'ยอมรับเมื่อ ${formatThaiDateTime(r.termsAcceptedAt!)}',
                    ),
                  ],
                  if (observer) ...[
                    const SizedBox(height: 12),
                    const _Note(
                      icon: Icons.admin_panel_settings_rounded,
                      text:
                          'มุมมองผู้ดูแลระบบ ดูได้อย่างเดียว '
                          'เห็นรูปและแชทเฉพาะคำขอที่มีการแจ้งปัญหา',
                    ),
                  ],
                  if (r.hasDispute) ...[
                    const SizedBox(height: 12),
                    _DisputeBanner(request: r),
                  ],
                  if (r.status == RequestStatus.borrowed) ...[
                    const SizedBox(height: 12),
                    _DueBanner(request: r),
                  ],
                  if (isBorrower && r.status == RequestStatus.approved) ...[
                    const SizedBox(height: 12),
                    SecretCodeCard(
                      key: ValueKey('code-${r.id}-borrower'),
                      requestId: r.id,
                      role: SecretRole.borrower,
                      title: 'รหัสรับของของคุณ',
                      instruction:
                          'เมื่อได้รับของและตรวจสภาพแล้ว ให้บอกรหัสนี้กับเจ้าของ '
                          'เพื่อยืนยันว่าคุณได้รับของจริง',
                      warning: 'อย่าบอกรหัสก่อนได้รับของ',
                    ),
                  ],
                  if (isOwner && r.status == RequestStatus.borrowed) ...[
                    const SizedBox(height: 12),
                    SecretCodeCard(
                      key: ValueKey('code-${r.id}-owner'),
                      requestId: r.id,
                      role: SecretRole.owner,
                      title: 'รหัสรับคืนของคุณ',
                      instruction:
                          'เมื่อได้รับของคืนและตรวจสภาพแล้ว ให้บอกรหัสนี้กับผู้ยืม '
                          'เพื่อปิดการยืม',
                      warning: 'อย่าบอกรหัสก่อนได้รับของคืนครบ',
                    ),
                  ],
                  if (!observer &&
                      (r.status == RequestStatus.approved ||
                          r.status == RequestStatus.borrowed)) ...[
                    const SizedBox(height: 12),
                    _NextSteps(request: r, isOwner: isOwner),
                  ],
                  const SizedBox(height: 16),
                  ..._actions(r, isOwner, isBorrower, photos),
                  if (r.chatOpen) ...[
                    const SizedBox(height: 10),
                    observer
                        ? OutlinedButton.icon(
                            onPressed: () => ChatScreen.open(context, r.id),
                            icon: const Icon(Icons.forum_outlined),
                            label: const Text('ดูแชทของคำขอนี้'),
                          )
                        : _chatAndDisputeRow(r),
                  ],
                  if (_hasEvidence(r, photos)) ...[
                    const SizedBox(height: 20),
                    _PhotosSection(request: r, photos: photos),
                  ],
                  const SizedBox(height: 24),
                ],
              );
            },
          ),
        );
      },
    );
  }

  bool _hasEvidence(BorrowRequest r, Map<String, RequestPhoto> photos) =>
      r.status == RequestStatus.borrowed ||
      r.status == RequestStatus.returned ||
      photos.isNotEmpty ||
      r.handoverPhoto.isNotEmpty;

  Widget _spinnerOr(Widget child) => _busy
      ? const SizedBox(
          width: 22,
          height: 22,
          child: CircularProgressIndicator(
            strokeWidth: 2.4,
            color: Colors.white,
          ),
        )
      : child;

  Widget _chatAndDisputeRow(BorrowRequest r) {
    final unread = r.hasUnreadFor(_uid);
    return Row(
      children: [
        Expanded(
          flex: 3,
          child: FilledButton.tonalIcon(
            style: FilledButton.styleFrom(minimumSize: const Size(0, 50)),
            onPressed: () => ChatScreen.open(context, r.id),
            icon: Badge(
              isLabelVisible: unread,
              smallSize: 9,
              child: const Icon(Icons.chat_rounded),
            ),
            label: Text(unread ? 'แชท (ข้อความใหม่)' : 'แชท'),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 2,
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(0, 50),
              foregroundColor: AppColors.warning,
            ),
            onPressed: () => showDisputeSheet(context, r),
            icon: const Icon(Icons.report_problem_rounded),
            label: const Text('แจ้งปัญหา'),
          ),
        ),
      ],
    );
  }

  List<Widget> _actions(
    BorrowRequest r,
    bool isOwner,
    bool isBorrower,
    Map<String, RequestPhoto> photos,
  ) {
    if (isOwner) {
      switch (r.status) {
        case RequestStatus.pending:
          return [
            FilledButton.icon(
              onPressed: _busy ? null : () => _approve(r),
              icon: const Icon(Icons.check_rounded),
              label: _spinnerOr(const Text('อนุมัติ')),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _busy ? null : () => _reject(r),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.danger,
              ),
              icon: const Icon(Icons.close_rounded),
              label: const Text('ปฏิเสธ'),
            ),
          ];
        case RequestStatus.approved:
          return [
            FilledButton.icon(
              onPressed: _busy ? null : () => _handover(r),
              icon: const Icon(Icons.pin_rounded),
              label: _spinnerOr(const Text('กรอกรหัสรับของ และถ่ายรูปส่งมอบ')),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _busy ? null : () => _reject(r),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.danger,
              ),
              icon: const Icon(Icons.undo_rounded),
              label: const Text('ยกเลิกการอนุมัติ'),
            ),
          ];
        case RequestStatus.borrowed:
          return [
            OutlinedButton.icon(
              onPressed: _busy ? null : () => _ownerReturn(r),
              icon: const Icon(Icons.move_to_inbox_rounded),
              label: const Text('ยืนยันรับคืนเอง (ผู้ยืมกรอกรหัสไม่ได้)'),
            ),
          ];
        case RequestStatus.returned:
          return [
            if (!photos.containsKey(PhotoSlot.returnOwner) &&
                r.returnPhoto.isEmpty) ...[
              OutlinedButton.icon(
                onPressed: _busy
                    ? null
                    : () => _addPhoto(
                        r,
                        PhotoSlot.returnOwner,
                        'ถ่ายรูปตรวจสภาพของที่ได้รับคืน',
                      ),
                icon: const Icon(Icons.add_a_photo_rounded),
                label: const Text('ถ่ายรูปตรวจสภาพตอนรับคืน'),
              ),
              const SizedBox(height: 10),
            ],
            if (!r.reviewedByOwner)
              FilledButton.icon(
                onPressed: () => _review(r),
                icon: const Icon(Icons.star_rounded),
                label: const Text('รีวิวผู้ยืม'),
              )
            else
              const _Note(text: 'คุณรีวิวผู้ยืมแล้ว'),
          ];
        default:
          return [];
      }
    }
    if (isBorrower) {
      switch (r.status) {
        case RequestStatus.pending:
          return [
            OutlinedButton.icon(
              onPressed: _busy ? null : () => _cancel(r),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.danger,
              ),
              icon: const Icon(Icons.cancel_outlined),
              label: const Text('ยกเลิกคำขอ'),
            ),
          ];
        case RequestStatus.borrowed:
          return [
            if (!photos.containsKey(PhotoSlot.handoverBorrower)) ...[
              FilledButton.tonalIcon(
                onPressed: _busy
                    ? null
                    : () => _addPhoto(
                        r,
                        PhotoSlot.handoverBorrower,
                        'ถ่ายรูปสภาพของที่ได้รับ',
                      ),
                icon: const Icon(Icons.add_a_photo_rounded),
                label: const Text('ถ่ายรูปสภาพของที่ได้รับ (แนะนำ)'),
              ),
              const SizedBox(height: 10),
            ],
            FilledButton.icon(
              onPressed: _busy ? null : () => _returnWithCode(r),
              icon: const Icon(Icons.pin_rounded),
              label: _spinnerOr(const Text('คืนของ: กรอกรหัสจากเจ้าของ')),
            ),
          ];
        case RequestStatus.returned:
          return [
            if (!r.reviewedByBorrower)
              FilledButton.icon(
                onPressed: () => _review(r),
                icon: const Icon(Icons.star_rounded),
                label: const Text('รีวิวเจ้าของ'),
              )
            else
              const _Note(text: 'คุณรีวิวเจ้าของแล้ว'),
          ];
        default:
          return [];
      }
    }
    return [];
  }
}

class _InfoCard extends StatelessWidget {
  final BorrowRequest request;
  final bool isOwner;
  final bool observer;

  const _InfoCard({
    required this.request,
    required this.isOwner,
    required this.observer,
  });

  void _openUser(BuildContext context, String id) {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => UserProfileScreen(userId: id)));
  }

  @override
  Widget build(BuildContext context) {
    final r = request;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            StatusChip.request(r.status),
            const SizedBox(height: 10),
            InkWell(
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => ItemDetailScreen(itemId: r.itemId),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      r.itemName,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const Icon(Icons.open_in_new_rounded, size: 20),
                ],
              ),
            ),
            const Divider(height: 24),
            if (observer || isOwner)
              _InfoRow(
                icon: Icons.person_rounded,
                label: 'ผู้ยืม',
                value: r.borrowerName,
                onTap: () => _openUser(context, r.borrowerId),
              ),
            if (observer || !isOwner)
              _InfoRow(
                icon: Icons.person_rounded,
                label: 'เจ้าของ',
                value: r.ownerName,
                onTap: () => _openUser(context, r.ownerId),
              ),
            if (r.createdAt != null)
              _InfoRow(
                icon: Icons.send_rounded,
                label: 'ส่งคำขอเมื่อ',
                value: formatThaiDateTime(r.createdAt!),
              ),
            _InfoRow(
              icon: Icons.event_rounded,
              label: 'กำหนดคืน',
              value: formatThaiDate(r.dueDate),
              valueColor: r.isOverdue ? AppColors.danger : null,
            ),
            if (r.borrowedAt != null)
              _InfoRow(
                icon: Icons.outbox_rounded,
                label: 'ส่งมอบเมื่อ',
                value: formatThaiDateTime(r.borrowedAt!),
              ),
            if (r.returnedAt != null)
              _InfoRow(
                icon: Icons.move_to_inbox_rounded,
                label: r.returnedBy == r.borrowerId
                    ? 'คืนเมื่อ (ยืนยันด้วยรหัส)'
                    : 'คืนเมื่อ',
                value: formatThaiDateTime(r.returnedAt!),
                valueColor: r.onTime == false
                    ? AppColors.danger
                    : AppColors.primaryDark,
              ),
            if (r.message.isNotEmpty) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '"${r.message}"',
                  style: const TextStyle(fontStyle: FontStyle.italic),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color? valueColor;
  final VoidCallback? onTap;

  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
    this.valueColor,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            Icon(icon, size: 18, color: AppColors.textMuted),
            const SizedBox(width: 10),
            Text(label, style: const TextStyle(color: AppColors.textMuted)),
            const Spacer(),
            Flexible(
              child: Text(
                value,
                textAlign: TextAlign.end,
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: valueColor,
                ),
              ),
            ),
            if (onTap != null)
              const Icon(Icons.chevron_right_rounded, size: 18),
          ],
        ),
      ),
    );
  }
}

class _DueBanner extends StatelessWidget {
  final BorrowRequest request;
  const _DueBanner({required this.request});

  @override
  Widget build(BuildContext context) {
    final r = request;
    final Color color;
    final String text;
    if (r.isOverdue) {
      color = AppColors.danger;
      text = 'เลยกำหนดคืนมาแล้ว ${-r.daysLeft} วัน';
    } else if (r.daysLeft == 0) {
      color = const Color(0xFFF59E0B);
      text = 'ครบกำหนดคืนวันนี้';
    } else {
      color = AppColors.primary;
      text = 'เหลือเวลาอีก ${r.daysLeft} วันก่อนถึงกำหนดคืน';
    }
    return _Banner(color: color, icon: Icons.timer_outlined, title: text);
  }
}

class _DisputeBanner extends StatelessWidget {
  final BorrowRequest request;
  const _DisputeBanner({required this.request});

  @override
  Widget build(BuildContext context) {
    final r = request;
    return _Banner(
      color: DisputeStatus.color(r.disputeStatus),
      icon: Icons.report_problem_rounded,
      title: DisputeStatus.label(r.disputeStatus),
      subtitle: r.disputeNote.isEmpty
          ? null
          : 'บันทึกจากผู้ดูแล: ${r.disputeNote}',
    );
  }
}

class _Banner extends StatelessWidget {
  final Color color;
  final IconData icon;
  final String title;
  final String? subtitle;

  const _Banner({
    required this.color,
    required this.icon,
    required this.title,
    this.subtitle,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(color: color, fontWeight: FontWeight.w600),
                ),
                if (subtitle != null) ...[
                  const SizedBox(height: 4),
                  Text(subtitle!, style: const TextStyle(fontSize: 13)),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NextSteps extends StatelessWidget {
  final BorrowRequest request;
  final bool isOwner;

  const _NextSteps({required this.request, required this.isOwner});

  List<String> get _steps {
    final approved = request.status == RequestStatus.approved;
    if (isOwner && approved) {
      return const [
        'นัดวันเวลาและจุดนัดพบกับผู้ยืมในแชท',
        'ตรวจสภาพของพร้อมกับผู้ยืม',
        'ขอรหัสรับของ 6 หลักจากผู้ยืม',
        'กดปุ่มด้านล่าง กรอกรหัส แล้วถ่ายรูปของ',
        'ส่งของให้ผู้ยืมหลังกรอกรหัสสำเร็จแล้วเท่านั้น',
      ];
    }
    if (!isOwner && approved) {
      return const [
        'นัดวันเวลาและจุดนัดพบกับเจ้าของในแชท',
        'ตรวจสภาพของก่อนรับ',
        'บอกรหัสรับของด้านบนให้เจ้าของ เมื่อพร้อมรับของ',
        'ถ่ายรูปสภาพของที่ได้รับเก็บไว้ (ปุ่มจะขึ้นหลังรับของ)',
      ];
    }
    if (isOwner) {
      return const [
        'เมื่อผู้ยืมนำของมาคืน ตรวจสภาพให้เรียบร้อย',
        'บอกรหัสรับคืนด้านบนให้ผู้ยืมกรอก',
        'ถ้าผู้ยืมใช้แอพไม่ได้ กด "ยืนยันรับคืนเอง" แทน',
      ];
    }
    return const [
      'นัดวันคืนกับเจ้าของในแชท',
      'คืนของและตรวจสภาพพร้อมกับเจ้าของ',
      'ขอรหัสรับคืน 6 หลักจากเจ้าของ',
      'กดปุ่ม "คืนของ" กรอกรหัส แล้วถ่ายรูป',
    ];
  }

  @override
  Widget build(BuildContext context) {
    final steps = _steps;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.checklist_rounded, color: AppColors.primary),
                SizedBox(width: 8),
                Text(
                  'ขั้นตอนต่อไป',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                ),
              ],
            ),
            const SizedBox(height: 8),
            for (var i = 0; i < steps.length; i++)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CircleAvatar(
                      radius: 10,
                      backgroundColor: AppColors.primary,
                      child: Text(
                        '${i + 1}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(child: Text(steps[i])),
                  ],
                ),
              ),
            const Divider(height: 20),
            const Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.shield_outlined, size: 18, color: AppColors.warning),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'นัดเจอในที่สาธารณะ ตรวจสภาพของด้วยกันก่อนยืนยัน '
                    'และอย่าโอนเงินให้คนที่ไม่รู้จัก',
                    style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _PhotosSection extends StatelessWidget {
  final BorrowRequest request;
  final Map<String, RequestPhoto> photos;

  const _PhotosSection({required this.request, required this.photos});

  RequestPhoto? _photo(String slot) {
    final p = photos[slot];
    if (p != null) return p;
    // รูปจากเวอร์ชันก่อน (เก็บไว้ในเอกสารคำขอ)
    if (slot == PhotoSlot.handoverOwner && request.handoverPhoto.isNotEmpty) {
      return RequestPhoto(slot: slot, image: request.handoverPhoto, uid: '');
    }
    if (slot == PhotoSlot.returnOwner && request.returnPhoto.isNotEmpty) {
      return RequestPhoto(slot: slot, image: request.returnPhoto, uid: '');
    }
    return null;
  }

  Widget _row(String phase, List<(String, String)> slots) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(phase, style: const TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < slots.length; i++) ...[
              if (i > 0) const SizedBox(width: 12),
              Expanded(
                child: _PhotoBox(
                  title: '$phase ${slots[i].$2}',
                  label: slots[i].$2,
                  photo: _photo(slots[i].$1),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'รูปหลักฐานสภาพของ',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
        ),
        const Text(
          'รูปที่บันทึกแล้วแก้ไขหรือลบไม่ได้',
          style: TextStyle(fontSize: 12, color: AppColors.textMuted),
        ),
        const SizedBox(height: 12),
        _row('ตอนส่งมอบ', const [
          (PhotoSlot.handoverOwner, 'จากเจ้าของ'),
          (PhotoSlot.handoverBorrower, 'จากผู้ยืม'),
        ]),
        const SizedBox(height: 16),
        _row('ตอนคืน', const [
          (PhotoSlot.returnBorrower, 'จากผู้ยืม'),
          (PhotoSlot.returnOwner, 'จากเจ้าของ'),
        ]),
      ],
    );
  }
}

class _PhotoBox extends StatelessWidget {
  final String title;
  final String label;
  final RequestPhoto? photo;

  const _PhotoBox({required this.title, required this.label, this.photo});

  @override
  Widget build(BuildContext context) {
    final p = photo;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GestureDetector(
          onTap: p == null
              ? null
              : () => FullScreenImage.open(context, p.image, title),
          child: AspectRatio(
            aspectRatio: 1,
            child: p == null
                ? Container(
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.border),
                    ),
                    alignment: Alignment.center,
                    child: const Text(
                      'ยังไม่มีรูป',
                      style: TextStyle(color: AppColors.textMuted),
                    ),
                  )
                : Base64Image(
                    data: p.image,
                    borderRadius: BorderRadius.circular(14),
                  ),
          ),
        ),
        const SizedBox(height: 6),
        Text(label, style: const TextStyle(fontWeight: FontWeight.w500)),
        if (p?.createdAt != null)
          Text(
            formatThaiDateTime(p!.createdAt!),
            style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
          ),
      ],
    );
  }
}

class _Note extends StatelessWidget {
  final String text;
  final IconData icon;
  const _Note({required this.text, this.icon = Icons.check_circle_rounded});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(icon, color: AppColors.primary),
          const SizedBox(width: 10),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}

/// ข้อมูลความน่าเชื่อถือของผู้ขอยืม ให้เจ้าของดูก่อนอนุมัติ
class _BorrowerTrust extends StatefulWidget {
  final String userId;
  const _BorrowerTrust({required this.userId});

  @override
  State<_BorrowerTrust> createState() => _BorrowerTrustState();
}

class _BorrowerTrustState extends State<_BorrowerTrust> {
  late final Stream<AppUser> _user = FirestoreService.userStream(widget.userId);

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AppUser>(
      stream: _user,
      builder: (context, snap) {
        final u = snap.data;
        if (u == null) {
          return const Card(
            child: SizedBox(
              height: 90,
              child: Center(child: CircularProgressIndicator()),
            ),
          );
        }
        final stats = u.returnStats;
        final pct = stats.onTimePercent;
        return Card(
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => UserProfileScreen(userId: u.id),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'ข้อมูลผู้ขอยืม',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      UserAvatar(photo: u.photo, name: u.name, radius: 24),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    u.name,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                if (u.emailVerified) ...[
                                  const SizedBox(width: 4),
                                  const VerifiedBadge(),
                                ],
                              ],
                            ),
                            if (u.createdAt != null)
                              Text(
                                'สมาชิกตั้งแต่ ${formatThaiDate(u.createdAt!)}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textMuted,
                                ),
                              ),
                          ],
                        ),
                      ),
                      const Icon(Icons.chevron_right_rounded),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      if (u.emailVerified)
                        const StatusChip(
                          label: 'ยืนยันอีเมลแล้ว',
                          color: AppColors.primary,
                          icon: Icons.verified_rounded,
                        )
                      else
                        const StatusChip(
                          label: 'ยังไม่ยืนยันอีเมล',
                          color: AppColors.warning,
                          icon: Icons.mark_email_unread_rounded,
                        ),
                      if (u.isNewMember)
                        const StatusChip(
                          label: 'สมาชิกใหม่',
                          color: AppColors.info,
                          icon: Icons.fiber_new_rounded,
                        ),
                      if (stats.late > 0)
                        StatusChip(
                          label: 'เคยคืนช้า ${stats.late} ครั้ง',
                          color: AppColors.danger,
                          icon: Icons.schedule_rounded,
                        ),
                    ],
                  ),
                  const Divider(height: 22),
                  Row(
                    children: [
                      Expanded(
                        child: _Stat(
                          value: u.ratingCount == 0
                              ? '-'
                              : u.rating.toStringAsFixed(1),
                          label: '${u.ratingCount} รีวิว',
                          child: RatingStars(rating: u.rating, size: 13),
                        ),
                      ),
                      Expanded(
                        child: _Stat(
                          value: pct == null
                              ? '-'
                              : '${pct.toStringAsFixed(0)}%',
                          label: 'คืนตรงเวลา',
                        ),
                      ),
                      Expanded(
                        child: _Stat(
                          value: '${stats.total}',
                          label: 'ยืม-คืนสำเร็จ',
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Stat extends StatelessWidget {
  final String value;
  final String label;
  final Widget? child;

  const _Stat({required this.value, required this.label, this.child});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
        ?child,
        Text(
          label,
          style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
        ),
      ],
    );
  }
}
