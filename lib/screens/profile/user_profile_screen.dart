import 'package:flutter/material.dart';

import '../../models/app_user.dart';
import '../../models/item.dart';
import '../../models/review.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_service.dart';
import '../../theme.dart';
import '../../utils/constants.dart';
import '../../widgets/empty_state.dart';
import '../../widgets/item_card.dart';
import '../../widgets/report_dialog.dart';
import '../admin/admin_screen.dart';
import '../items/item_detail_screen.dart';
import 'profile_widgets.dart';

class UserProfileScreen extends StatefulWidget {
  final String userId;
  final int initialTab;
  const UserProfileScreen({
    super.key,
    required this.userId,
    this.initialTab = 0,
  });

  @override
  State<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends State<UserProfileScreen> {
  late final Stream<AppUser> _user;
  late final Stream<AppUser> _me;
  late final Stream<List<Item>> _items;
  late final Stream<List<Review>> _reviews;
  late final Stream<bool> _isAdmin;

  bool get _isMe => widget.userId == AuthService.uid;

  @override
  void initState() {
    super.initState();
    _user = FirestoreService.userStream(widget.userId);
    _me = FirestoreService.userStream(AuthService.uid);
    _items = FirestoreService.itemsByOwner(widget.userId);
    _reviews = FirestoreService.reviewsFor(widget.userId);
    _isAdmin = FirestoreService.isAdminStream(AuthService.uid);
  }

  Future<void> _toggleBlock(AppUser user, bool blocked) async {
    if (blocked) {
      await FirestoreService.unblockUser(AuthService.uid, user.id);
      if (mounted) showSnack(context, 'เลิกบล็อก ${user.name} แล้ว');
      return;
    }
    final ok = await confirmDialog(
      context,
      title: 'บล็อก ${user.name}?',
      message:
          'คุณจะไม่เห็นของจากผู้ใช้นี้ '
          'และผู้ใช้นี้จะส่งคำขอยืมถึงคุณไม่ได้',
      confirmText: 'บล็อก',
      danger: true,
    );
    if (!ok) return;
    await FirestoreService.blockUser(AuthService.uid, user.id);
    if (mounted) showSnack(context, 'บล็อก ${user.name} แล้ว');
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<AppUser>(
      stream: _user,
      builder: (context, snap) {
        final user = snap.data;
        if (snap.hasError) {
          return Scaffold(
            appBar: AppBar(),
            body: ErrorView(error: snap.error),
          );
        }
        if (user == null) {
          return Scaffold(appBar: AppBar(), body: const LoadingView());
        }
        return StreamBuilder<AppUser>(
          stream: _me,
          builder: (context, meSnap) {
            final blocked = meSnap.data?.blocked.contains(user.id) ?? false;
            return DefaultTabController(
              length: 2,
              initialIndex: widget.initialTab,
              child: Scaffold(
                appBar: AppBar(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  title: Text(
                    _isMe ? 'โปรไฟล์ของฉัน' : 'โปรไฟล์',
                    style: const TextStyle(color: Colors.white),
                  ),
                  flexibleSpace: Container(
                    decoration: const BoxDecoration(
                      gradient: AppColors.headerGradient,
                    ),
                  ),
                  actions: [
                    if (!_isMe)
                      StreamBuilder<bool>(
                        stream: _isAdmin,
                        builder: (context, a) => a.data == true
                            ? IconButton(
                                tooltip: user.banned
                                    ? 'ยกเลิกระงับ (ผู้ดูแล)'
                                    : 'ระงับผู้ใช้ (ผู้ดูแล)',
                                icon: Icon(
                                  user.banned
                                      ? Icons.lock_open_rounded
                                      : Icons.gavel_rounded,
                                ),
                                onPressed: () => confirmBanUser(context, user),
                              )
                            : const SizedBox.shrink(),
                      ),
                    if (!_isMe)
                      PopupMenuButton<String>(
                        onSelected: (v) {
                          if (v == 'report') {
                            showReportDialog(
                              context,
                              targetId: user.id,
                              targetType: 'user',
                              targetName: user.name,
                            );
                          } else if (v == 'block') {
                            _toggleBlock(user, blocked);
                          }
                        },
                        itemBuilder: (_) => [
                          const PopupMenuItem(
                            value: 'report',
                            child: ListTile(
                              leading: Icon(Icons.flag_outlined),
                              title: Text('รายงานผู้ใช้'),
                            ),
                          ),
                          PopupMenuItem(
                            value: 'block',
                            child: ListTile(
                              leading: Icon(
                                blocked
                                    ? Icons.lock_open_rounded
                                    : Icons.block_rounded,
                                color: blocked ? null : AppColors.danger,
                              ),
                              title: Text(blocked ? 'เลิกบล็อก' : 'บล็อก'),
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
                body: NestedScrollView(
                  headerSliverBuilder: (context, _) => [
                    SliverToBoxAdapter(child: ProfileHeader(user: user)),
                    if (user.banned)
                      SliverToBoxAdapter(
                        child: Container(
                          margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.danger.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Row(
                            children: [
                              Icon(
                                Icons.gavel_rounded,
                                color: AppColors.danger,
                              ),
                              SizedBox(width: 8),
                              Expanded(
                                child: Text('ผู้ใช้นี้ถูกระงับโดยผู้ดูแลระบบ'),
                              ),
                            ],
                          ),
                        ),
                      ),
                    if (blocked)
                      SliverToBoxAdapter(
                        child: Container(
                          margin: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.danger.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Row(
                            children: [
                              Icon(
                                Icons.block_rounded,
                                color: AppColors.danger,
                              ),
                              SizedBox(width: 8),
                              Expanded(child: Text('คุณบล็อกผู้ใช้นี้อยู่')),
                            ],
                          ),
                        ),
                      ),
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                      sliver: SliverToBoxAdapter(child: StatsRow(user: user)),
                    ),
                    const SliverToBoxAdapter(
                      child: TabBar(
                        tabs: [
                          Tab(text: 'ของให้ยืม'),
                          Tab(text: 'รีวิว'),
                        ],
                      ),
                    ),
                  ],
                  body: TabBarView(children: [_itemsTab(), _reviewsTab()]),
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _itemsTab() {
    return StreamBuilder<List<Item>>(
      stream: _items,
      builder: (context, snap) {
        final items = _isMe
            ? snap.data
            : snap.data?.where((i) => !i.hidden).toList();
        if (items == null) return const LoadingView();
        if (items.isEmpty) {
          return const EmptyState(
            icon: Icons.inventory_2_outlined,
            title: 'ยังไม่มีของให้ยืม',
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: items.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, i) => ItemListTile(
            item: items[i],
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => ItemDetailScreen(itemId: items[i].id),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _reviewsTab() {
    return StreamBuilder<List<Review>>(
      stream: _reviews,
      builder: (context, snap) {
        final reviews = snap.data;
        if (reviews == null) return const LoadingView();
        if (reviews.isEmpty) {
          return const EmptyState(
            icon: Icons.rate_review_outlined,
            title: 'ยังไม่มีรีวิว',
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: reviews.length,
          separatorBuilder: (_, _) => const SizedBox(height: 10),
          itemBuilder: (context, i) => ReviewTile(review: reviews[i]),
        );
      },
    );
  }
}
