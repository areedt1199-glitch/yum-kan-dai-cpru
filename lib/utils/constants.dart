import 'package:flutter/material.dart';

class Category {
  final String name;
  final IconData icon;
  const Category(this.name, this.icon);
}

const List<Category> kCategories = [
  Category('เครื่องมือช่าง', Icons.handyman_rounded),
  Category('อุปกรณ์ครัว', Icons.kitchen_rounded),
  Category('อิเล็กทรอนิกส์', Icons.devices_other_rounded),
  Category('กีฬาและแคมป์ปิ้ง', Icons.sports_soccer_rounded),
  Category('หนังสือ', Icons.menu_book_rounded),
  Category('เสื้อผ้าและแฟชั่น', Icons.checkroom_rounded),
  Category('ของเล่นและเด็ก', Icons.toys_rounded),
  Category('ทำสวน', Icons.yard_rounded),
  Category('ยานพาหนะ', Icons.pedal_bike_rounded),
  Category('ของใช้ในบ้าน', Icons.chair_rounded),
  Category('อื่น ๆ', Icons.category_rounded),
];

IconData categoryIcon(String name) {
  for (final c in kCategories) {
    if (c.name == name) return c.icon;
  }
  return Icons.category_rounded;
}

const List<String> kBannedKeywords = [
  'ปืน',
  'กระสุน',
  'ระเบิด',
  'ดินปืน',
  'ยาเสพติด',
  'ยาบ้า',
  'ไอซ์',
  'เฮโรอีน',
  'โคเคน',
  'กัญชา',
  'กระท่อม',
  'อาวุธ',
  'มีดพก',
  'ดาบ',
  'สารพิษ',
  'แก๊สน้ำตา',
  'สเปรย์พริกไทย',
  'ของปลอม',
  'ของโจร',
  'บุหรี่ไฟฟ้า',
];

String? findBannedKeyword(String text) {
  final lower = text.toLowerCase();
  for (final k in kBannedKeywords) {
    if (lower.contains(k)) return k;
  }
  return null;
}

const List<String> kReportReasons = [
  'ของผิดกฎหมายหรืออันตราย',
  'ข้อมูลหลอกลวง',
  'ไม่คืนของหรือคืนของเสียหาย',
  'พฤติกรรมไม่เหมาะสม',
  'สแปมหรือโฆษณา',
  'อื่น ๆ',
];

const List<String> _thaiMonthsShort = [
  'ม.ค.',
  'ก.พ.',
  'มี.ค.',
  'เม.ย.',
  'พ.ค.',
  'มิ.ย.',
  'ก.ค.',
  'ส.ค.',
  'ก.ย.',
  'ต.ค.',
  'พ.ย.',
  'ธ.ค.',
];

String formatThaiDate(DateTime d) {
  return '${d.day} ${_thaiMonthsShort[d.month - 1]} ${d.year + 543}';
}

String formatThaiDateTime(DateTime d) {
  final hh = d.hour.toString().padLeft(2, '0');
  final mm = d.minute.toString().padLeft(2, '0');
  return '${formatThaiDate(d)} $hh:$mm น.';
}

String timeAgo(DateTime d) {
  final diff = DateTime.now().difference(d);
  if (diff.inMinutes < 1) return 'เมื่อสักครู่';
  if (diff.inMinutes < 60) return '${diff.inMinutes} นาทีที่แล้ว';
  if (diff.inHours < 24) return '${diff.inHours} ชั่วโมงที่แล้ว';
  if (diff.inDays < 30) return '${diff.inDays} วันที่แล้ว';
  return formatThaiDate(d);
}

String formatDistance(double? meters) {
  if (meters == null) return 'ไม่ทราบระยะ';
  if (meters < 1000) return '~${(meters / 100).ceil() * 100} ม.';
  return '~${(meters / 1000).toStringAsFixed(1)} กม.';
}

double roughCoordinate(double value) {
  return (value * 100).roundToDouble() / 100;
}

void showSnack(BuildContext context, String message, {bool error = false}) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: error ? const Color(0xFFE5484D) : null,
      ),
    );
}

Future<bool> confirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String confirmText = 'ยืนยัน',
  bool danger = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('ยกเลิก'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            minimumSize: const Size(90, 44),
            backgroundColor: danger ? const Color(0xFFE5484D) : null,
          ),
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(confirmText),
        ),
      ],
    ),
  );
  return result ?? false;
}
