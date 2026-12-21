import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/item.dart';
import '../theme.dart';
import 'constants.dart';

const kAppUrl = 'https://yumkandai.web.app';

String itemLink(String itemId) => '$kAppUrl/item/$itemId';

String _shareText(Item item) =>
    'ยืม "${item.name}" ได้ที่แอพ ยืมกันได้ 👉 ${itemLink(item.id)}';

/// ลิงก์ของที่เปิดแอพมา เช่น /item/abc หรือ /#/item/abc (อ่านครั้งเดียว)
class DeepLink {
  static String? _itemId;

  /// เรียกใน main() ก่อน runApp เพราะ Flutter จะรีเซ็ต URL หลังเริ่มแอพ
  static void capture() {
    _itemId = _parse();
  }

  static String? takeItemId() {
    final id = _itemId;
    _itemId = null;
    return id;
  }

  static String? _parse() {
    String? fromSegments(List<String> segs) {
      final i = segs.indexOf('item');
      if (i >= 0 && i + 1 < segs.length && segs[i + 1].isNotEmpty) {
        return segs[i + 1];
      }
      return null;
    }

    final base = Uri.base;
    return fromSegments(base.pathSegments) ??
        fromSegments(
          base.fragment.split('/').where((s) => s.isNotEmpty).toList(),
        );
  }
}

Future<void> showShareItemSheet(BuildContext context, Item item) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'แชร์ "${item.name}"',
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            SelectableText(
              itemLink(item.id),
              style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
            ),
            const SizedBox(height: 12),
            ListTile(
              leading: const CircleAvatar(
                backgroundColor: Color(0xFF06C755),
                child: Text(
                  'LINE',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              title: const Text('แชร์ลง LINE'),
              subtitle: const Text('ส่งให้เพื่อนหรือกลุ่มหมู่บ้าน'),
              onTap: () async {
                Navigator.pop(ctx);
                final uri = Uri.parse(
                  'https://line.me/R/share?text=${Uri.encodeComponent(_shareText(item))}',
                );
                final ok = await launchUrl(
                  uri,
                  mode: LaunchMode.externalApplication,
                );
                if (!ok && context.mounted) {
                  showSnack(context, 'เปิด LINE ไม่ได้', error: true);
                }
              },
            ),
            ListTile(
              leading: const CircleAvatar(
                backgroundColor: AppColors.surfaceStrong,
                child: Icon(Icons.ios_share_rounded, color: AppColors.primary),
              ),
              title: const Text('แชร์ผ่านแอพอื่น'),
              subtitle: const Text('Messenger, อีเมล, SMS ฯลฯ'),
              onTap: () async {
                Navigator.pop(ctx);
                try {
                  await SharePlus.instance.share(
                    ShareParams(text: _shareText(item), subject: item.name),
                  );
                } catch (_) {
                  await Clipboard.setData(
                    ClipboardData(text: itemLink(item.id)),
                  );
                  if (context.mounted) {
                    showSnack(context, 'คัดลอกลิงก์แล้ว นำไปวางแชร์ได้เลย');
                  }
                }
              },
            ),
            ListTile(
              leading: const CircleAvatar(
                backgroundColor: AppColors.surfaceStrong,
                child: Icon(Icons.link_rounded, color: AppColors.primary),
              ),
              title: const Text('คัดลอกลิงก์'),
              onTap: () async {
                Navigator.pop(ctx);
                await Clipboard.setData(ClipboardData(text: itemLink(item.id)));
                if (context.mounted) showSnack(context, 'คัดลอกลิงก์แล้ว');
              },
            ),
          ],
        ),
      ),
    ),
  );
}
