import 'package:flutter/material.dart';

import '../../models/app_notification.dart';
import '../../models/borrow_request.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_service.dart';
import '../../theme.dart';
import '../../utils/constants.dart';
import '../../widgets/empty_state.dart';
import '../requests/request_detail_screen.dart';

/// ปุ่มกระดิ่งพร้อมตัวเลขแจ้งเตือนที่ยังไม่อ่าน
class NotificationBell extends StatefulWidget {
  const NotificationBell({super.key});

  @override
  State<NotificationBell> createState() => _NotificationBellState();
}

class _NotificationBellState extends State<NotificationBell> {
  late final Stream<List<AppNotification>> _stream =
      FirestoreService.notificationsStream(AuthService.uid);

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<AppNotification>>(
      stream: _stream,
      builder: (context, snap) {
        final unread = (snap.data ?? const []).where((n) => !n.read).length;
        return IconButton(
          tooltip: 'การแจ้งเตือน',
          style: IconButton.styleFrom(
            backgroundColor: AppColors.surface,
            side: const BorderSide(color: AppColors.border),
            minimumSize: const Size(48, 48),
          ),
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const NotificationsScreen()),
          ),
          icon: Badge(
            isLabelVisible: unread > 0,
            label: Text(unread > 99 ? '99+' : '$unread'),
            child: Icon(
              unread > 0
                  ? Icons.notifications_active_rounded
                  : Icons.notifications_none_rounded,
              color: AppColors.primary,
            ),
          ),
        );
      },
    );
  }
}

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final String _uid = AuthService.uid;
  late final Stream<List<AppNotification>> _stream =
      FirestoreService.notificationsStream(_uid);
  late final Stream<List<BorrowRequest>> _borrowing =
      FirestoreService.myBorrowRequests(_uid);
  List<AppNotification> _latest = const [];

  void _open(AppNotification n) {
    if (!n.read) {
      FirestoreService.markNotificationRead(_uid, n.id).catchError((_) {});
    }
    _openRequest(n.requestId);
  }

  void _openRequest(String requestId) {
    if (requestId.isEmpty) return;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => RequestDetailScreen(requestId: requestId),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('การแจ้งเตือน'),
        actions: [
          TextButton.icon(
            onPressed: () async {
              if (_latest.every((n) => n.read)) return;
              await FirestoreService.markAllNotificationsRead(_uid, _latest);
            },
            icon: const Icon(Icons.done_all_rounded),
            label: const Text('อ่านทั้งหมด'),
          ),
        ],
      ),
      body: StreamBuilder<List<BorrowRequest>>(
        stream: _borrowing,
        builder: (context, bs) {
          // เตือนวันคืน คำนวณจากของที่กำลังยืมอยู่ (ไม่ต้องใช้เซิร์ฟเวอร์)
          final dueSoon =
              (bs.data ?? const <BorrowRequest>[])
                  .where(
                    (r) =>
                        r.status == RequestStatus.borrowed && r.daysLeft <= 1,
                  )
                  .toList()
                ..sort((a, b) => a.dueDate.compareTo(b.dueDate));
          return StreamBuilder<List<AppNotification>>(
            stream: _stream,
            builder: (context, snap) {
              if (snap.hasError) return ErrorView(error: snap.error);
              final list = snap.data;
              if (list == null) return const LoadingView();
              _latest = list;
              if (list.isEmpty && dueSoon.isEmpty) {
                return const EmptyState(
                  icon: Icons.notifications_none_rounded,
                  title: 'ยังไม่มีการแจ้งเตือน',
                  subtitle: 'คำขอใหม่ ข้อความ และการยืม-คืนจะแสดงที่นี่',
                );
              }
              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  for (final r in dueSoon) ...[
                    _DueTile(request: r, onTap: () => _openRequest(r.id)),
                    const SizedBox(height: 8),
                  ],
                  for (final n in list) ...[
                    _NotificationTile(notification: n, onTap: () => _open(n)),
                    const SizedBox(height: 8),
                  ],
                ],
              );
            },
          );
        },
      ),
    );
  }
}

class _DueTile extends StatelessWidget {
  final BorrowRequest request;
  final VoidCallback onTap;
  const _DueTile({required this.request, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final r = request;
    final overdue = r.isOverdue;
    final color = overdue ? AppColors.danger : AppColors.warning;
    return Card(
      color: color.withValues(alpha: 0.08),
      child: ListTile(
        onTap: onTap,
        leading: CircleAvatar(
          backgroundColor: color.withValues(alpha: 0.15),
          child: Icon(Icons.timer_outlined, color: color),
        ),
        title: Text(
          overdue
              ? 'เลยกำหนดคืน "${r.itemName}" แล้ว'
              : r.daysLeft == 0
              ? 'วันนี้ต้องคืน "${r.itemName}"'
              : 'พรุ่งนี้ต้องคืน "${r.itemName}"',
          style: TextStyle(fontWeight: FontWeight.w600, color: color),
        ),
        subtitle: Text(
          'กำหนดคืน ${formatThaiDate(r.dueDate)} กับ ${r.ownerName}',
        ),
        trailing: const Icon(Icons.chevron_right_rounded),
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  final AppNotification notification;
  final VoidCallback onTap;
  const _NotificationTile({required this.notification, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final n = notification;
    final color = NotifType.color(n.type);
    return Card(
      color: n.read ? null : AppColors.primary.withValues(alpha: 0.06),
      child: ListTile(
        onTap: onTap,
        leading: CircleAvatar(
          backgroundColor: color.withValues(alpha: 0.15),
          child: Icon(NotifType.icon(n.type), color: color),
        ),
        title: Text(
          n.title,
          style: TextStyle(
            fontWeight: n.read ? FontWeight.w500 : FontWeight.w700,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(n.body, maxLines: 2, overflow: TextOverflow.ellipsis),
            if (n.createdAt != null)
              Text(
                timeAgo(n.createdAt!),
                style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.textMuted,
                ),
              ),
          ],
        ),
        trailing: n.read
            ? null
            : Container(
                width: 10,
                height: 10,
                decoration: const BoxDecoration(
                  color: AppColors.primary,
                  shape: BoxShape.circle,
                ),
              ),
      ),
    );
  }
}
