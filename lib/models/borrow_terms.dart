/// เงื่อนไขการยืมที่เจ้าของตั้งไว้ และผู้ยืมต้องกดยอมรับก่อนส่งคำขอ
class BorrowTerms {
  static const defaultMaxDays = 90;

  /// มูลค่าของโดยประมาณ (บาท) 0 = ไม่ระบุ
  final int value;

  /// เงินมัดจำเงินสดตอนรับของ (บาท) 0 = ไม่มี
  final int deposit;

  /// ยืมได้นานสุดกี่วัน
  final int maxDays;

  /// เงื่อนไขเพิ่มเติม เช่น ถ้าชำรุดต้องซ่อมหรือชดใช้
  final String conditions;

  const BorrowTerms({
    this.value = 0,
    this.deposit = 0,
    this.maxDays = defaultMaxDays,
    this.conditions = '',
  });

  factory BorrowTerms.fromMap(Map<String, dynamic>? d) {
    if (d == null) return const BorrowTerms();
    return BorrowTerms(
      value: (d['value'] ?? 0) as int,
      deposit: (d['deposit'] ?? 0) as int,
      maxDays: (d['maxDays'] ?? defaultMaxDays) as int,
      conditions: (d['conditions'] ?? '') as String,
    );
  }

  Map<String, dynamic> toMap() => {
    'value': value,
    'deposit': deposit,
    'maxDays': maxDays,
    'conditions': conditions,
  };

  bool get hasDeposit => deposit > 0;

  bool get isEmpty =>
      value == 0 &&
      deposit == 0 &&
      maxDays == defaultMaxDays &&
      conditions.isEmpty;

  /// สำหรับเอกสารที่ไม่มีข้อมูลเงื่อนไขเลย (ของที่ลงก่อนมีฟีเจอร์นี้)
  static BorrowTerms fromItemData(Map<String, dynamic> d) => BorrowTerms(
    value: (d['value'] ?? 0) as int,
    deposit: (d['deposit'] ?? 0) as int,
    maxDays: (d['maxDays'] ?? defaultMaxDays) as int,
    conditions: (d['conditions'] ?? '') as String,
  );
}

String formatBaht(int amount) {
  final s = amount.toString();
  final buf = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buf.write(',');
    buf.write(s[i]);
  }
  return '$buf บาท';
}
