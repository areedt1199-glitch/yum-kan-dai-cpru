import 'package:flutter/material.dart';

import '../../theme.dart';

/// นโยบายความเป็นส่วนตัว (ตาม พ.ร.บ.คุ้มครองข้อมูลส่วนบุคคล พ.ศ. 2562)
class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  static const updated = '28 ต.ค. 2569';

  static Future<void> open(BuildContext context) {
    return Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const PrivacyPolicyScreen()));
  }

  static const _sections = [
    (
      Icons.inventory_2_outlined,
      'ข้อมูลที่เราเก็บ',
      '• ข้อมูลบัญชี: ชื่อที่แสดง อีเมล และรูปโปรไฟล์ (ถ้ามี)\n'
          '• ข้อมูลของที่ลงให้ยืม: ชื่อ รายละเอียด รูปภาพ หมวดหมู่ แท็ก และเงื่อนไขการยืม\n'
          '• ตำแหน่งแบบคร่าว ๆ (รัศมีประมาณ 1 กม.) ของของที่ลงไว้ ไม่เก็บพิกัดจริงของคุณ\n'
          '• ข้อมูลการยืม-คืน: คำขอ วันกำหนดคืน รูปหลักฐานตอนส่งมอบและตอนคืน รีวิว และสถิติการคืน\n'
          '• ข้อความในแชทของแต่ละคำขอ และรายงานหรือเรื่องที่แจ้งปัญหา',
    ),
    (
      Icons.flag_outlined,
      'เราใช้ข้อมูลเพื่ออะไร',
      '• ให้บริการยืม-คืนของในชุมชน เช่น แสดงของใกล้ตัว ส่งคำขอ และนัดรับของ\n'
          '• สร้างความน่าเชื่อถือ เช่น คะแนนรีวิว และสถิติคืนตรงเวลา\n'
          '• เก็บหลักฐานไว้ช่วยตรวจสอบเมื่อมีข้อพิพาท\n'
          '• ดูแลความปลอดภัยของชุมชน เช่น ตรวจรายงานและระงับบัญชีที่ทำผิดกติกา',
    ),
    (
      Icons.visibility_outlined,
      'ใครเห็นข้อมูลของคุณ',
      '• ผู้ใช้ทุกคน: ชื่อ รูปโปรไฟล์ ของที่ลงไว้ (พร้อมตำแหน่งคร่าว ๆ) คะแนน และรีวิว\n'
          '• คู่กรณีของคำขอเท่านั้น: แชท รูปหลักฐาน และรายละเอียดการยืม-คืน\n'
          '• ผู้ดูแลระบบ: ดูแชทและรูปหลักฐานได้เฉพาะคำขอที่มีการแจ้งปัญหา\n'
          '• ไม่มีใครเห็นอีเมลของคุณ นอกจากตัวคุณเอง\n'
          '• เราไม่ขาย และไม่ส่งข้อมูลของคุณให้บุคคลภายนอกเพื่อการโฆษณา',
    ),
    (
      Icons.cloud_outlined,
      'การจัดเก็บข้อมูล',
      'ข้อมูลเก็บบน Firebase ของ Google ซึ่งอาจตั้งอยู่นอกประเทศไทย '
          'การเข้าถึงข้อมูลถูกควบคุมด้วยกฎความปลอดภัย (security rules) '
          'ที่อนุญาตให้เฉพาะคนที่เกี่ยวข้องเห็นข้อมูลแต่ละส่วน',
    ),
    (
      Icons.history_rounded,
      'ระยะเวลาเก็บข้อมูล',
      'เราเก็บข้อมูลตลอดที่คุณยังใช้บัญชีอยู่ เมื่อคุณลบบัญชี ระบบจะลบโปรไฟล์ '
          'ของที่ลงไว้ การแจ้งเตือน และคำขอที่ยังรออนุมัติทันที '
          'ส่วนประวัติการยืม-คืนที่เสร็จแล้ว (ข้อความแชท รูปหลักฐาน และรีวิว) '
          'จะยังเก็บไว้ เพราะเป็นหลักฐานของอีกฝ่ายด้วย',
    ),
    (
      Icons.gavel_rounded,
      'สิทธิของคุณตาม PDPA',
      '• ขอดูและแก้ไขข้อมูลของตัวเอง (แก้ชื่อและรูปได้ที่หน้าโปรไฟล์)\n'
          '• ลบบัญชีได้เองที่ โปรไฟล์ → ลบบัญชี\n'
          '• ถอนความยินยอม หรือคัดค้านการใช้ข้อมูล\n'
          '• ขอให้ลบข้อมูลส่วนที่เหลือ หรือร้องเรียนเรื่องข้อมูลส่วนบุคคล '
          'ผ่านปุ่ม "รายงาน" ในแอพเพื่อติดต่อผู้ดูแลระบบ',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('นโยบายความเป็นส่วนตัว')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          const Text(
            'แอพ "ยืมกันได้" ให้ความสำคัญกับข้อมูลส่วนบุคคลของคุณ '
            'หน้านี้อธิบายว่าเราเก็บข้อมูลอะไร ใช้ทำอะไร และคุณมีสิทธิอะไรบ้าง',
            style: TextStyle(height: 1.5),
          ),
          const SizedBox(height: 4),
          const Text(
            'ปรับปรุงล่าสุด $updated',
            style: TextStyle(fontSize: 12, color: AppColors.textMuted),
          ),
          const SizedBox(height: 16),
          for (final (icon, title, body) in _sections) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(icon, color: AppColors.primary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            title,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(body, style: const TextStyle(height: 1.6)),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}
