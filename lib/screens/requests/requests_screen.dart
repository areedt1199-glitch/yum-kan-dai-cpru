import 'package:flutter/material.dart';

import '../../models/borrow_request.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_service.dart';
import '../../theme.dart';
import '../../utils/constants.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/status_chip.dart';
import 'request_detail_screen.dart';

class RequestsScreen extends StatefulWidget {
  const RequestsScreen({super.key});

  @override
  State<RequestsScreen> createState() => _RequestsScreenState();
}

class _RequestsScreenState extends State<RequestsScreen> {
  late final Stream<List<BorrowRequest>> _incoming;
  late final Stream<List<BorrowRequest>> _mine;

  @override
  void initState() {
    super.initState();
    _incoming = FirestoreService.incomingRequests(AuthService.uid);
    _mine = FirestoreService.myBorrowRequests(AuthService.uid);
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('คำขอยืม'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'คนขอยืมของฉัน'),
              Tab(text: 'ของที่ฉันยืม'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _RequestList(stream: _incoming, asOwner: true),
            _RequestList(stream: _mine, asOwner: false),
          ],
        ),
      ),
    );
  }
}

class _RequestList extends StatefulWidget {
  final Stream<List<BorrowRequest>> stream;
  final bool asOwner;
  const _RequestList({required this.stream, required this.asOwner});

  @override
  State<_RequestList> createState() => _RequestListState();
}

class _RequestListState extends State<_RequestList>
    with AutomaticKeepAliveClientMixin {
  String _filter = 'active';

  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return StreamBuilder<List<BorrowRequest>>(
      stream: widget.stream,
      builder: (context, snap) {
        if (snap.hasError) return ErrorView(error: snap.error);
        if (!snap.hasData) return const LoadingView();
        final all = snap.data!;
        final list = all
            .where((r) => _filter == 'active' ? r.isActive : !r.isActive)
            .toList();
        if (_filter == 'active') {
          const order = {
            RequestStatus.pending: 0,
            RequestStatus.borrowed: 1,
            RequestStatus.approved: 2,
          };
          list.sort((a, b) {
            final s = order[a.status]!.compareTo(order[b.status]!);
            if (s != 0) return s;
            return a.dueDate.compareTo(b.dueDate);
          });
        }
        final activeCount = all.where((r) => r.isActive).length;
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: SegmentedButton<String>(
                segments: [
                  ButtonSegment(
                    value: 'active',
                    label: Text('กำลังดำเนินการ ($activeCount)'),
                  ),
                  ButtonSegment(
                    value: 'history',
                    label: Text('ประวัติ (${all.length - activeCount})'),
                  ),
                ],
                selected: {_filter},
                onSelectionChanged: (s) => setState(() => _filter = s.first),
              ),
            ),
            Expanded(
              child: list.isEmpty
                  ? EmptyState(
                      icon: widget.asOwner
                          ? Icons.inbox_rounded
                          : Icons.shopping_bag_outlined,
                      title: _filter == 'active'
                          ? (widget.asOwner
                                ? 'ยังไม่มีคำขอยืมเข้ามา'
                                : 'คุณยังไม่ได้ยืมของ')
                          : 'ยังไม่มีประวัติ',
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: list.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 10),
                      itemBuilder: (context, i) => RequestCard(
                        request: list[i],
                        asOwner: widget.asOwner,
                      ),
                    ),
            ),
          ],
        );
      },
    );
  }
}

class RequestCard extends StatelessWidget {
  final BorrowRequest request;
  final bool asOwner;
  const RequestCard({super.key, required this.request, required this.asOwner});

  @override
  Widget build(BuildContext context) {
    final r = request;
    final other = asOwner ? r.borrowerName : r.ownerName;
    String? hint;
    Color hintColor = AppColors.textMuted;
    if (r.status == RequestStatus.borrowed) {
      if (r.isOverdue) {
        hint = 'เลยกำหนดคืน ${-r.daysLeft} วัน';
        hintColor = AppColors.danger;
      } else if (r.daysLeft == 0) {
        hint = 'ครบกำหนดคืนวันนี้';
        hintColor = const Color(0xFFF59E0B);
      } else {
        hint = 'เหลือเวลาอีก ${r.daysLeft} วัน';
        hintColor = AppColors.primaryDark;
      }
    } else if (r.status == RequestStatus.pending && asOwner) {
      hint = 'แตะเพื่ออนุมัติหรือปฏิเสธ';
      hintColor = const Color(0xFFF59E0B);
    } else if (r.status == RequestStatus.approved) {
      hint = asOwner
          ? 'นัดส่งมอบ แล้วกรอกรหัสจากผู้ยืม'
          : 'แสดงรหัสรับของให้เจ้าของตอนรับของ';
      hintColor = AppColors.info;
    } else if (r.status == RequestStatus.returned) {
      final reviewed = asOwner ? r.reviewedByOwner : r.reviewedByBorrower;
      if (!reviewed) {
        hint = 'อย่าลืมให้คะแนน $other';
        hintColor = AppColors.accent;
      } else if (r.onTime != null) {
        hint = r.onTime! ? 'คืนตรงเวลา' : 'คืนล่าช้า';
        hintColor = r.onTime! ? AppColors.primaryDark : AppColors.danger;
      }
    }
    final unread = r.hasUnreadFor(AuthService.uid);
    if (unread) {
      hint = 'มีข้อความใหม่ในแชท';
      hintColor = AppColors.primary;
    }
    if (r.disputeOpen) {
      hint = 'แจ้งปัญหาแล้ว รอผู้ดูแลตรวจสอบ';
      hintColor = AppColors.warning;
    }
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => RequestDetailScreen(requestId: r.id),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: RequestStatus.color(r.status).withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  RequestStatus.icon(r.status),
                  color: RequestStatus.color(r.status),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      r.itemName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                      ),
                    ),
                    Text(
                      '${asOwner ? 'ผู้ยืม' : 'เจ้าของ'}: $other • '
                      'คืน ${formatThaiDate(r.dueDate)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        StatusChip.request(r.status),
                        if (hint != null) ...[
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              hint,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                color: hintColor,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
              if (unread)
                const Padding(
                  padding: EdgeInsets.only(right: 4),
                  child: Icon(
                    Icons.mark_chat_unread_rounded,
                    color: AppColors.primary,
                    size: 20,
                  ),
                ),
              const Icon(Icons.chevron_right_rounded),
            ],
          ),
        ),
      ),
    );
  }
}
