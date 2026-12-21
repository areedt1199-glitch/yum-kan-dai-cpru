import 'package:flutter/material.dart';

import '../../models/app_user.dart';
import '../../models/item.dart';
import '../../models/report.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_service.dart';
import '../../theme.dart';
import '../../utils/constants.dart';
import '../../widgets/base64_image.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/status_chip.dart';
import '../../widgets/user_avatar.dart';
import '../items/item_detail_screen.dart';
import '../profile/user_profile_screen.dart';
import '../requests/request_detail_screen.dart';

class AdminScreen extends StatelessWidget {
  const AdminScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: const Row(
            children: [
              Icon(
                Icons.admin_panel_settings_rounded,
                color: AppColors.primary,
              ),
              SizedBox(width: 8),
              Text('แผงผู้ดูแลระบบ'),
            ],
          ),
          bottom: const TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [
              Tab(icon: Icon(Icons.insights_rounded), text: 'ภาพรวม'),
              Tab(icon: Icon(Icons.flag_rounded), text: 'รายงาน'),
              Tab(icon: Icon(Icons.people_alt_rounded), text: 'ผู้ใช้'),
              Tab(icon: Icon(Icons.inventory_2_rounded), text: 'รายการของ'),
            ],
          ),
        ),
        body: const TabBarView(
          children: [_OverviewTab(), _ReportsTab(), _UsersTab(), _ItemsTab()],
        ),
      ),
    );
  }
}

// ---------------- ภาพรวม ----------------

class _OverviewTab extends StatefulWidget {
  const _OverviewTab();

  @override
  State<_OverviewTab> createState() => _OverviewTabState();
}

class _OverviewTabState extends State<_OverviewTab> {
  late Future<Map<String, int>> _future;

  @override
  void initState() {
    super.initState();
    _future = FirestoreService.adminStats();
  }

  Future<void> _refresh() async {
    setState(() => _future = FirestoreService.adminStats());
    await _future;
  }

  @override
  Widget build(BuildContext context) {
    return RefreshIndicator(
      onRefresh: _refresh,
      child: FutureBuilder<Map<String, int>>(
        future: _future,
        builder: (context, snap) {
          if (snap.hasError) {
            return ListView(children: [ErrorView(error: snap.error)]);
          }
          final s = snap.data;
          if (s == null) return const LoadingView();
          final tiles = [
            (
              'ผู้ใช้ทั้งหมด',
              s['users']!,
              Icons.people_alt_rounded,
              AppColors.info,
            ),
            (
              'ผู้ใช้ที่ถูกระงับ',
              s['banned']!,
              Icons.block_rounded,
              AppColors.danger,
            ),
            (
              'รายการของ',
              s['items']!,
              Icons.inventory_2_rounded,
              AppColors.primary,
            ),
            (
              'ของที่ถูกยืมอยู่',
              s['itemsBorrowed']!,
              Icons.swap_horiz_rounded,
              const Color(0xFF8B5CF6),
            ),
            (
              'คำขอยืมทั้งหมด',
              s['requests']!,
              Icons.inbox_rounded,
              const Color(0xFFF59E0B),
            ),
            (
              'กำลังยืมอยู่ตอนนี้',
              s['borrowing']!,
              Icons.schedule_rounded,
              const Color(0xFF8B5CF6),
            ),
            (
              'รายงานรอตรวจสอบ',
              s['openReports']!,
              Icons.flag_rounded,
              AppColors.danger,
            ),
            (
              'รีวิวทั้งหมด',
              s['reviews']!,
              Icons.star_rounded,
              AppColors.accent,
            ),
          ];
          return GridView.builder(
            padding: const EdgeInsets.all(16),
            physics: const AlwaysScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 220,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.35,
            ),
            itemCount: tiles.length,
            itemBuilder: (context, i) {
              final (label, value, icon, color) = tiles[i];
              return Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: color.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(icon, color: color, size: 20),
                      ),
                      const Spacer(),
                      Text(
                        '$value',
                        style: const TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        label,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

// ---------------- รายงาน ----------------

class _ReportsTab extends StatefulWidget {
  const _ReportsTab();

  @override
  State<_ReportsTab> createState() => _ReportsTabState();
}

class _ReportsTabState extends State<_ReportsTab>
    with AutomaticKeepAliveClientMixin {
  late final Stream<List<Report>> _stream;
  bool _openOnly = true;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _stream = FirestoreService.reportsStream();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return StreamBuilder<List<Report>>(
      stream: _stream,
      builder: (context, snap) {
        if (snap.hasError) return ErrorView(error: snap.error);
        final all = snap.data;
        if (all == null) return const LoadingView();
        final openCount = all.where((r) => r.isOpen).length;
        final list = all.where((r) => !_openOnly || r.isOpen).toList();
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: SegmentedButton<bool>(
                segments: [
                  ButtonSegment(
                    value: true,
                    label: Text('รอตรวจสอบ ($openCount)'),
                  ),
                  ButtonSegment(
                    value: false,
                    label: Text('ทั้งหมด (${all.length})'),
                  ),
                ],
                selected: {_openOnly},
                onSelectionChanged: (s) => setState(() => _openOnly = s.first),
              ),
            ),
            Expanded(
              child: list.isEmpty
                  ? const EmptyState(
                      icon: Icons.verified_rounded,
                      title: 'ไม่มีรายงานที่ต้องตรวจสอบ',
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: list.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, i) => _ReportCard(report: list[i]),
                    ),
            ),
          ],
        );
      },
    );
  }
}

class _ReportCard extends StatelessWidget {
  final Report report;
  const _ReportCard({required this.report});

  Future<void> _close(BuildContext context, String status) async {
    final note = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          status == ReportStatus.resolved
              ? 'ปิดเรื่อง: จัดการแล้ว'
              : 'ปิดเรื่อง: ไม่ผิดกฎ',
        ),
        content: TextField(
          controller: note,
          maxLines: 2,
          decoration: InputDecoration(
            hintText: report.isRequest
                ? 'บันทึกถึงคู่กรณี (ทั้งสองฝ่ายจะเห็น)'
                : 'บันทึกของผู้ดูแล (ไม่บังคับ)',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('ยกเลิก'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(90, 44)),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('ยืนยัน'),
          ),
        ],
      ),
    );
    final text = note.text.trim();
    note.dispose();
    if (ok != true) return;
    try {
      await FirestoreService.setReportStatus(
        report,
        status,
        AuthService.uid,
        note: text,
      );
      if (context.mounted) showSnack(context, 'ปิดเรื่องแล้ว');
    } catch (e) {
      if (context.mounted) showSnack(context, 'ไม่สำเร็จ: $e', error: true);
    }
  }

  void _openTarget(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => report.isItem
            ? ItemDetailScreen(itemId: report.targetId)
            : report.isRequest
            ? RequestDetailScreen(requestId: report.targetId)
            : UserProfileScreen(userId: report.targetId),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final r = report;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                StatusChip(
                  label: ReportStatus.label(r.status),
                  color: ReportStatus.color(r.status),
                  icon: Icons.flag_rounded,
                ),
                const SizedBox(width: 8),
                StatusChip(
                  label: r.isItem
                      ? 'รายการของ'
                      : r.isRequest
                      ? 'ข้อพิพาทการยืม'
                      : 'ผู้ใช้',
                  color: r.isRequest ? AppColors.warning : AppColors.info,
                  icon: r.isItem
                      ? Icons.inventory_2_rounded
                      : r.isRequest
                      ? Icons.report_problem_rounded
                      : Icons.person_rounded,
                ),
                const Spacer(),
                if (r.createdAt != null)
                  Text(
                    timeAgo(r.createdAt!),
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textMuted,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            InkWell(
              onTap: () => _openTarget(context),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      r.targetName.isEmpty ? r.targetId : r.targetName,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const Icon(Icons.open_in_new_rounded, size: 18),
                ],
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'เหตุผล: ${r.reason}',
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
            if (r.detail.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text('"${r.detail}"', style: const TextStyle(fontSize: 13)),
            ],
            const SizedBox(height: 4),
            FutureBuilder<AppUser>(
              future: FirestoreService.getUser(r.reporterId),
              builder: (context, s) => Text(
                'รายงานโดย ${s.data?.name ?? '...'}',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textMuted,
                ),
              ),
            ),
            if (r.adminNote.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                'บันทึกผู้ดูแล: ${r.adminNote}',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.primaryDark,
                ),
              ),
            ],
            if (r.isOpen) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 42),
                      ),
                      onPressed: () => _close(context, ReportStatus.dismissed),
                      child: const Text('ไม่ผิดกฎ'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 42),
                      ),
                      onPressed: () => _close(context, ReportStatus.resolved),
                      child: const Text('จัดการแล้ว'),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ---------------- ผู้ใช้ ----------------

Future<void> confirmBanUser(BuildContext context, AppUser user) async {
  final ban = !user.banned;
  final ok = await confirmDialog(
    context,
    title: ban ? 'ระงับ ${user.name}?' : 'ยกเลิกระงับ ${user.name}?',
    message: ban
        ? 'ผู้ใช้นี้จะลงของ ขอยืม และรีวิวไม่ได้ และของทั้งหมดของผู้ใช้จะถูกซ่อน'
        : 'ผู้ใช้จะกลับมาใช้งานได้ตามปกติ และของที่ถูกซ่อนจะกลับมาแสดง',
    confirmText: ban ? 'ระงับผู้ใช้' : 'ยกเลิกระงับ',
    danger: ban,
  );
  if (!ok) return;
  try {
    await FirestoreService.setUserBanned(user.id, ban, AuthService.uid);
    if (context.mounted) {
      showSnack(context, ban ? 'ระงับผู้ใช้แล้ว' : 'ยกเลิกระงับแล้ว');
    }
  } catch (e) {
    if (context.mounted) showSnack(context, 'ไม่สำเร็จ: $e', error: true);
  }
}

class _UsersTab extends StatefulWidget {
  const _UsersTab();

  @override
  State<_UsersTab> createState() => _UsersTabState();
}

class _UsersTabState extends State<_UsersTab>
    with AutomaticKeepAliveClientMixin {
  late final Stream<List<AppUser>> _stream;
  String _query = '';
  bool _bannedOnly = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _stream = FirestoreService.allUsersStream();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return StreamBuilder<List<AppUser>>(
      stream: _stream,
      builder: (context, snap) {
        if (snap.hasError) return ErrorView(error: snap.error);
        final all = snap.data;
        if (all == null) return const LoadingView();
        final q = _query.trim().toLowerCase();
        final list = all
            .where((u) => !_bannedOnly || u.banned)
            .where((u) => q.isEmpty || u.name.toLowerCase().contains(q))
            .toList();
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: TextField(
                onChanged: (v) => setState(() => _query = v),
                decoration: const InputDecoration(
                  hintText: 'ค้นหาชื่อผู้ใช้',
                  prefixIcon: Icon(Icons.search_rounded),
                ),
              ),
            ),
            SwitchListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16),
              title: Text(
                'เฉพาะผู้ใช้ที่ถูกระงับ '
                '(${all.where((u) => u.banned).length})',
              ),
              value: _bannedOnly,
              onChanged: (v) => setState(() => _bannedOnly = v),
            ),
            Expanded(
              child: list.isEmpty
                  ? const EmptyState(
                      icon: Icons.person_search_rounded,
                      title: 'ไม่พบผู้ใช้',
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      itemCount: list.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, i) {
                        final u = list[i];
                        final isMe = u.id == AuthService.uid;
                        final pct = u.returnStats.onTimePercent;
                        return Card(
                          child: ListTile(
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => UserProfileScreen(userId: u.id),
                              ),
                            ),
                            leading: UserAvatar(photo: u.photo, name: u.name),
                            title: Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    isMe ? '${u.name} (คุณ)' : u.name,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (u.banned) ...[
                                  const SizedBox(width: 6),
                                  const StatusChip(
                                    label: 'ถูกระงับ',
                                    color: AppColors.danger,
                                  ),
                                ],
                              ],
                            ),
                            subtitle: Text(
                              '⭐ ${u.ratingCount == 0 ? '-' : u.rating.toStringAsFixed(1)}'
                              ' • คืนตรงเวลา '
                              '${pct == null ? '-' : '${pct.toStringAsFixed(0)}%'}'
                              ' • ${u.returnStats.total} ครั้ง',
                              style: const TextStyle(fontSize: 12),
                            ),
                            trailing: isMe
                                ? null
                                : IconButton(
                                    tooltip: u.banned
                                        ? 'ยกเลิกระงับ'
                                        : 'ระงับผู้ใช้',
                                    icon: Icon(
                                      u.banned
                                          ? Icons.lock_open_rounded
                                          : Icons.block_rounded,
                                      color: u.banned
                                          ? AppColors.primary
                                          : AppColors.danger,
                                    ),
                                    onPressed: () => confirmBanUser(context, u),
                                  ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }
}

// ---------------- รายการของ ----------------

Future<void> toggleHideItem(BuildContext context, Item item) async {
  final hide = !item.hidden;
  final ok = await confirmDialog(
    context,
    title: hide ? 'ซ่อนรายการนี้?' : 'เลิกซ่อนรายการนี้?',
    message: hide
        ? 'ผู้ใช้อื่นจะไม่เห็นและขอยืม "${item.name}" ไม่ได้ เจ้าของยังเห็นอยู่'
        : '"${item.name}" จะกลับมาแสดงให้ทุกคนเห็น',
    confirmText: hide ? 'ซ่อน' : 'เลิกซ่อน',
    danger: hide,
  );
  if (!ok) return;
  try {
    await FirestoreService.setItemHidden(item.id, hide);
    if (context.mounted) {
      showSnack(context, hide ? 'ซ่อนรายการแล้ว' : 'เลิกซ่อนแล้ว');
    }
  } catch (e) {
    if (context.mounted) showSnack(context, 'ไม่สำเร็จ: $e', error: true);
  }
}

Future<bool> adminDeleteItem(BuildContext context, Item item) async {
  if (item.status == 'borrowed') {
    showSnack(
      context,
      'ลบไม่ได้ระหว่างที่ของถูกยืมอยู่ ให้ซ่อนไว้ก่อน',
      error: true,
    );
    return false;
  }
  final ok = await confirmDialog(
    context,
    title: 'ลบ "${item.name}" ถาวร?',
    message: 'คำขอยืมที่รออยู่จะถูกปฏิเสธอัตโนมัติ ลบแล้วกู้คืนไม่ได้',
    confirmText: 'ลบถาวร',
    danger: true,
  );
  if (!ok) return false;
  try {
    await FirestoreService.deleteItem(item);
    if (context.mounted) showSnack(context, 'ลบรายการแล้ว');
    return true;
  } catch (e) {
    if (context.mounted) showSnack(context, 'ลบไม่สำเร็จ: $e', error: true);
    return false;
  }
}

class _ItemsTab extends StatefulWidget {
  const _ItemsTab();

  @override
  State<_ItemsTab> createState() => _ItemsTabState();
}

class _ItemsTabState extends State<_ItemsTab>
    with AutomaticKeepAliveClientMixin {
  late final Stream<List<Item>> _stream;
  String _query = '';
  bool _hiddenOnly = false;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _stream = FirestoreService.itemsStream();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return StreamBuilder<List<Item>>(
      stream: _stream,
      builder: (context, snap) {
        if (snap.hasError) return ErrorView(error: snap.error);
        final all = snap.data;
        if (all == null) return const LoadingView();
        final list = all
            .where((i) => !_hiddenOnly || i.hidden)
            .where(
              (i) =>
                  i.matchesQuery(_query.trim()) ||
                  i.ownerName.toLowerCase().contains(_query.toLowerCase()),
            )
            .toList();
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: TextField(
                onChanged: (v) => setState(() => _query = v),
                decoration: const InputDecoration(
                  hintText: 'ค้นหาชื่อของหรือเจ้าของ',
                  prefixIcon: Icon(Icons.search_rounded),
                ),
              ),
            ),
            SwitchListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 16),
              title: Text(
                'เฉพาะรายการที่ถูกซ่อน '
                '(${all.where((i) => i.hidden).length})',
              ),
              value: _hiddenOnly,
              onChanged: (v) => setState(() => _hiddenOnly = v),
            ),
            Expanded(
              child: list.isEmpty
                  ? const EmptyState(
                      icon: Icons.inventory_2_outlined,
                      title: 'ไม่พบรายการ',
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      itemCount: list.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 8),
                      itemBuilder: (context, i) {
                        final item = list[i];
                        return Card(
                          clipBehavior: Clip.antiAlias,
                          child: ListTile(
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    ItemDetailScreen(itemId: item.id),
                              ),
                            ),
                            leading: Base64Image(
                              data: item.imageBase64,
                              width: 48,
                              height: 48,
                              borderRadius: BorderRadius.circular(10),
                              placeholderIcon: categoryIcon(item.category),
                            ),
                            title: Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    item.name,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (item.hidden) ...[
                                  const SizedBox(width: 6),
                                  const StatusChip(
                                    label: 'ซ่อนอยู่',
                                    color: AppColors.danger,
                                  ),
                                ],
                              ],
                            ),
                            subtitle: Text(
                              'โดย ${item.ownerName} • ${item.category}',
                              style: const TextStyle(fontSize: 12),
                            ),
                            trailing: PopupMenuButton<String>(
                              onSelected: (v) {
                                if (v == 'hide') {
                                  toggleHideItem(context, item);
                                } else if (v == 'delete') {
                                  adminDeleteItem(context, item);
                                }
                              },
                              itemBuilder: (_) => [
                                PopupMenuItem(
                                  value: 'hide',
                                  child: ListTile(
                                    leading: Icon(
                                      item.hidden
                                          ? Icons.visibility_rounded
                                          : Icons.visibility_off_rounded,
                                    ),
                                    title: Text(
                                      item.hidden ? 'เลิกซ่อน' : 'ซ่อนรายการ',
                                    ),
                                  ),
                                ),
                                const PopupMenuItem(
                                  value: 'delete',
                                  child: ListTile(
                                    leading: Icon(
                                      Icons.delete_forever_rounded,
                                      color: AppColors.danger,
                                    ),
                                    title: Text('ลบถาวร'),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }
}
