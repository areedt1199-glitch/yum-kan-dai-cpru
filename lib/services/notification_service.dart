import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../models/borrow_request.dart';
import '../utils/constants.dart';

class NotificationService {
  static final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  static bool _initialized = false;

  static const _reminderChannel = AndroidNotificationDetails(
    'due_reminder',
    'เตือนวันคืนของ',
    channelDescription: 'แจ้งเตือนก่อนถึงกำหนดคืนของที่ยืม',
    importance: Importance.high,
    priority: Priority.high,
  );

  static const _requestChannel = AndroidNotificationDetails(
    'borrow_request',
    'คำขอยืมและสถานะ',
    channelDescription: 'แจ้งเตือนคำขอยืมใหม่และการเปลี่ยนสถานะ',
    importance: Importance.high,
    priority: Priority.high,
  );

  static bool get _supported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static Future<void> init() async {
    if (_initialized || !_supported) return;
    tzdata.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Asia/Bangkok'));
    const settings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    );
    await _plugin.initialize(settings: settings);
    _initialized = true;
  }

  static Future<void> requestPermission() async {
    if (!_supported) return;
    await _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >()
        ?.requestNotificationsPermission();
  }

  static Future<void> showNow({
    required int id,
    required String title,
    required String body,
  }) async {
    if (!_supported) return;
    await _plugin.show(
      id: id,
      title: title,
      body: body,
      notificationDetails: const NotificationDetails(android: _requestChannel),
    );
  }

  static int _baseId(String requestId) => (requestId.hashCode & 0x0FFFFFFF) * 4;

  static int idFor(String key) => (key.hashCode & 0x3FFFFFFF);

  static Future<void> scheduleDueReminders(BorrowRequest r) async {
    if (!_supported) return;
    final base = _baseId(r.id);
    final now = tz.TZDateTime.now(tz.local);
    final due = r.dueDate;
    tz.TZDateTime at9(DateTime d) =>
        tz.TZDateTime(tz.local, d.year, d.month, d.day, 9);
    final dueDay = DateTime(due.year, due.month, due.day);
    final dayBefore = at9(dueDay.subtract(const Duration(days: 1)));
    final onDay = at9(dueDay);
    final overdue = at9(dueDay.add(const Duration(days: 1)));

    final schedules = [
      (
        id: base,
        time: dayBefore,
        title: 'พรุ่งนี้ถึงกำหนดคืนของแล้ว',
        body:
            'อย่าลืมคืน "${r.itemName}" ให้ ${r.ownerName} '
            'ภายใน ${formatThaiDate(due)}',
      ),
      (
        id: base + 1,
        time: onDay,
        title: 'วันนี้ครบกำหนดคืนของ',
        body: 'วันนี้ต้องคืน "${r.itemName}" ให้ ${r.ownerName} นะ',
      ),
      (
        id: base + 2,
        time: overdue,
        title: 'เลยกำหนดคืนของแล้ว',
        body: '"${r.itemName}" เลยกำหนดคืนแล้ว กรุณาติดต่อ ${r.ownerName}',
      ),
    ];

    for (final s in schedules) {
      await _plugin.cancel(id: s.id);
      if (s.time.isAfter(now)) {
        await _plugin.zonedSchedule(
          id: s.id,
          scheduledDate: s.time,
          notificationDetails: const NotificationDetails(
            android: _reminderChannel,
          ),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          title: s.title,
          body: s.body,
        );
      }
    }
  }

  static Future<void> cancelDueReminders(String requestId) async {
    if (!_supported) return;
    final base = _baseId(requestId);
    for (var i = 0; i < 3; i++) {
      await _plugin.cancel(id: base + i);
    }
  }

  static Future<void> cancelAll() async {
    if (!_supported) return;
    await _plugin.cancelAll();
  }
}
