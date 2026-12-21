import 'dart:async';

import 'package:flutter/material.dart';

import '../models/borrow_request.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import '../services/notification_service.dart';
import '../theme.dart';
import 'items/item_form_screen.dart';
import 'items/item_list_screen.dart';
import 'map/nearby_map_screen.dart';
import 'profile/profile_screen.dart';
import 'requests/requests_screen.dart';
import '../widgets/verify_email.dart';
import '../utils/share_item.dart';
import 'items/item_detail_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _index = 0;
  StreamSubscription<List<BorrowRequest>>? _incomingSub;
  StreamSubscription<List<BorrowRequest>>? _borrowSub;
  Map<String, BorrowRequest>? _knownIncoming;
  Map<String, BorrowRequest>? _knownMine;
  int _pendingCount = 0;
  int _unreadIncoming = 0;
  int _unreadMine = 0;

  @override
  void initState() {
    super.initState();
    NotificationService.requestPermission();
    final uid = AuthService.uid;
    _incomingSub = FirestoreService.incomingRequests(uid).listen(_onIncoming);
    _borrowSub = FirestoreService.myBorrowRequests(uid).listen(_onMine);
    // เปิดจากลิงก์แชร์ของ เช่น yumkandai.web.app/item/xxx
    final itemId = DeepLink.takeItemId();
    if (itemId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => ItemDetailScreen(itemId: itemId)),
        );
      });
    }
  }

  @override
  void dispose() {
    _incomingSub?.cancel();
    _borrowSub?.cancel();
    super.dispose();
  }

  void _notify(String key, String title, String body) {
    NotificationService.showNow(
      id: NotificationService.idFor(key),
      title: title,
      body: body,
    );
  }

  bool _newMessage(BorrowRequest before, BorrowRequest after, String uid) {
    final at = after.lastMessageAt;
    if (at == null || after.lastMessageBy.isEmpty) return false;
    if (after.lastMessageBy == uid) return false;
    final prev = before.lastMessageAt;
    return prev == null || at.isAfter(prev);
  }

  bool _newDispute(BorrowRequest before, BorrowRequest after, String uid) =>
      before.disputeStatus != after.disputeStatus &&
      after.disputeOpen &&
      after.disputedBy != uid;

  // คำขอที่คนอื่นส่งมาขอยืมของเรา
  void _onIncoming(List<BorrowRequest> list) {
    final uid = AuthService.uid;
    final known = _knownIncoming;
    if (known != null) {
      for (final r in list) {
        final before = known[r.id];
        if (before == null) {
          if (r.status == RequestStatus.pending) {
            _notify(
              'new-${r.id}',
              'มีคำขอยืมใหม่',
              '${r.borrowerName} ขอยืม "${r.itemName}"',
            );
          }
          continue;
        }
        if (before.status != r.status &&
            r.status == RequestStatus.returned &&
            r.returnedBy == r.borrowerId) {
          _notify(
            'ret-${r.id}',
            'ผู้ยืมคืนของแล้ว',
            '${r.borrowerName} คืน "${r.itemName}" ด้วยรหัสรับคืนเรียบร้อย',
          );
        }
        if (_newMessage(before, r, uid)) {
          _notify(
            'msg-${r.id}',
            'ข้อความใหม่จาก ${r.borrowerName}',
            'เรื่อง "${r.itemName}"',
          );
        }
        if (_newDispute(before, r, uid)) {
          _notify(
            'dsp-${r.id}',
            'มีการแจ้งปัญหา',
            '${r.borrowerName} แจ้งปัญหาเรื่อง "${r.itemName}" ถึงผู้ดูแลระบบ',
          );
        }
      }
    }
    _knownIncoming = {for (final r in list) r.id: r};
    if (!mounted) return;
    setState(() {
      _pendingCount = list
          .where((r) => r.status == RequestStatus.pending)
          .length;
      _unreadIncoming = list.where((r) => r.hasUnreadFor(uid)).length;
    });
  }

  // คำขอที่เราขอยืมของคนอื่น
  void _onMine(List<BorrowRequest> list) {
    final uid = AuthService.uid;
    final known = _knownMine;
    for (final r in list) {
      final before = known?[r.id];
      final changed =
          before == null ||
          before.status != r.status ||
          before.dueDate != r.dueDate;
      if (changed) {
        if (r.status == RequestStatus.borrowed) {
          NotificationService.scheduleDueReminders(r);
        } else {
          NotificationService.cancelDueReminders(r.id);
        }
      }
      if (known == null || before == null) continue;
      if (before.status != r.status) {
        String? title;
        if (r.status == RequestStatus.approved) {
          title = 'คำขอยืมได้รับการอนุมัติ คุยนัดรับของในแชทได้เลย';
        } else if (r.status == RequestStatus.rejected) {
          title = 'คำขอยืมถูกปฏิเสธ';
        } else if (r.status == RequestStatus.borrowed) {
          title = 'รับของเรียบร้อย เริ่มนับเวลายืมแล้ว';
        } else if (r.status == RequestStatus.returned) {
          title = 'คืนของเรียบร้อย';
        }
        if (title != null) {
          _notify(
            'status-${r.id}-${r.status}',
            title,
            '"${r.itemName}" จาก ${r.ownerName}',
          );
        }
      }
      if (_newMessage(before, r, uid)) {
        _notify(
          'msg-${r.id}',
          'ข้อความใหม่จาก ${r.ownerName}',
          'เรื่อง "${r.itemName}"',
        );
      }
      if (_newDispute(before, r, uid)) {
        _notify(
          'dsp-${r.id}',
          'มีการแจ้งปัญหา',
          '${r.ownerName} แจ้งปัญหาเรื่อง "${r.itemName}" ถึงผู้ดูแลระบบ',
        );
      }
    }
    _knownMine = {for (final r in list) r.id: r};
    if (!mounted) return;
    setState(() {
      _unreadMine = list.where((r) => r.hasUnreadFor(uid)).length;
    });
  }

  @override
  Widget build(BuildContext context) {
    final count = _pendingCount + _unreadIncoming + _unreadMine;
    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: const [
          ItemListScreen(),
          NearbyMapScreen(),
          RequestsScreen(),
          ProfileScreen(),
        ],
      ),
      floatingActionButton: _index == 0
          ? Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: GlowButton(
                onPressed: () async {
                  if (!await ensureEmailVerified(context)) return;
                  if (!context.mounted) return;
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const ItemFormScreen()),
                  );
                },
                icon: const Icon(Icons.add_rounded),
                label: 'ลงของให้ยืม',
              ),
            )
          : null,
      bottomNavigationBar: GlassPanel(
        child: NavigationBar(
          selectedIndex: _index,
          onDestinationSelected: (i) => setState(() => _index = i),
          destinations: [
            const NavigationDestination(
              icon: Icon(Icons.storefront_outlined),
              selectedIcon: Icon(Icons.storefront_rounded),
              label: 'หน้าแรก',
            ),
            const NavigationDestination(
              icon: Icon(Icons.map_outlined),
              selectedIcon: Icon(Icons.map_rounded),
              label: 'ใกล้ฉัน',
            ),
            NavigationDestination(
              icon: Badge(
                isLabelVisible: count > 0,
                label: Text('$count'),
                child: const Icon(Icons.inbox_outlined),
              ),
              selectedIcon: Badge(
                isLabelVisible: count > 0,
                label: Text('$count'),
                child: const Icon(Icons.inbox_rounded),
              ),
              label: 'คำขอ',
            ),
            const NavigationDestination(
              icon: Icon(Icons.person_outline_rounded),
              selectedIcon: Icon(Icons.person_rounded),
              label: 'โปรไฟล์',
            ),
          ],
        ),
      ),
    );
  }
}
