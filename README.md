# ยืมกันได้

แอพยืมของในชุมชน (Flutter + Firebase Auth + Cloud Firestore แบบฟรี ไม่มี Cloud Functions / Storage)

## โครงสร้างโปรเจกต์

```
pubspec.yaml
firestore.rules
android/app/build.gradle.kts
android/app/src/main/AndroidManifest.xml
android/gradle.properties
lib/
  main.dart
  firebase_options.dart            (ถูกเขียนทับโดย flutterfire configure)
  theme.dart
  utils/constants.dart
  models/app_user.dart
  models/item.dart
  models/borrow_request.dart
  models/review.dart
  services/auth_service.dart
  services/firestore_service.dart
  services/image_service.dart
  services/location_service.dart
  services/notification_service.dart
  widgets/base64_image.dart
  widgets/user_avatar.dart
  widgets/status_chip.dart
  widgets/rating_stars.dart
  widgets/empty_state.dart
  widgets/item_card.dart
  widgets/report_dialog.dart
  widgets/review_dialog.dart
  screens/home_screen.dart
  screens/auth/login_screen.dart
  screens/auth/register_screen.dart
  screens/items/item_list_screen.dart
  screens/items/item_detail_screen.dart
  screens/items/item_form_screen.dart
  screens/map/nearby_map_screen.dart
  screens/requests/requests_screen.dart
  screens/requests/request_detail_screen.dart
  screens/profile/profile_screen.dart
  screens/profile/profile_widgets.dart
  screens/profile/user_profile_screen.dart
```

## สถานะการตั้งค่า Firebase

- โปรเจกต์ Firebase: `yumkandai` (บัญชี peerawit.ohm2949@gmail.com, แผน Spark ฟรี)
- `lib/firebase_options.dart` และ `android/app/google-services.json` สร้างแล้ว (web + android)
- Firestore สร้างแล้ว และ deploy `firestore.rules` แล้ว (`firebase deploy --only firestore:rules`)

## ขั้นตอนที่ต้องทำเอง

1. เปิด https://console.firebase.google.com/project/yumkandai-cpru/authentication
   กด **Get started** → Sign-in method → เปิด **Email/Password** และ **Google** (เลือกอีเมลสนับสนุน) แล้วกด Save
2. รันเว็บแอพ
   ```
   flutter pub get
   flutter run -d chrome
   ```
   หรือ `flutter build web` แล้วเปิดโฟลเดอร์ `build/web` ผ่านเว็บเซิร์ฟเวอร์ใดก็ได้
3. ถ้าจะเผยแพร่บนเว็บจริง: ตั้งค่า hosting ใน `firebase.json` แล้ว `firebase deploy --only hosting`
   และเพิ่มโดเมนใน Authentication → Settings → Authorized domains
4. หมายเหตุ: แจ้งเตือนวันคืนของ (local notification) ทำงานเฉพาะบน Android

## ทดสอบด้วย Firebase Emulator (ไม่แตะข้อมูลจริง)

ต้องใช้ Java 21 ขึ้นไป (ใช้ตัวที่มากับ Android Studio ได้) และรันจากโฟลเดอร์ที่ path ไม่มีภาษาไทย
```
firebase emulators:start --only auth,firestore
flutter run -d chrome --dart-define=USE_EMULATOR=true
```

## ผู้ดูแลระบบ (แอดมิน)

ผู้ดูแลระบบคือผู้ใช้ที่มีเอกสาร `admins/{uid}` ใน Firestore (แอพเขียนเองไม่ได้ กันคนแต่งตั้งตัวเอง)

เพิ่มแอดมินใหม่:
1. ให้คนนั้นสมัครและเข้าแอพ 1 ครั้ง
2. Firebase Console → Firestore → collection `users` → หาชื่อคนนั้น แล้วคัดลอก Document ID (uid)
3. collection `admins` → Add document → Document ID = uid นั้น → เพิ่ม field `role` (string) = `admin` → Save
4. คนนั้นจะเห็นเมนู **แผงผู้ดูแลระบบ** ในหน้าโปรไฟล์ (ลบเอกสารเพื่อถอดสิทธิ์)

แอดมินทำได้: ดูสถิติ ตรวจรายงาน (ปิดเรื่องว่าจัดการแล้ว/ไม่ผิดกฎ) ระงับ/ยกเลิกระงับผู้ใช้ (ของของผู้ใช้จะถูกซ่อนอัตโนมัติ) ซ่อนหรือลบรายการของ

## ความปลอดภัยตอนยืม-คืน

- **แชทในแอพ** เปิดหลังเจ้าของอนุมัติ ส่งข้อความและปักหมุดจุดนัดพบได้ ไม่ต้องแลกเบอร์โทร
- **รหัสยืนยัน 6 หลัก** คนที่ "รับของ" เป็นคนถือรหัส อีกฝ่ายต้องกรอกรหัสนั้น
  - ส่งมอบ: ผู้ยืมบอกรหัสรับของ เจ้าของกรอก + ถ่ายรูป
  - คืนของ: เจ้าของบอกรหัสรับคืน ผู้ยืมกรอก + ถ่ายรูป (เวลาคืนนับตอนกรอกรหัส)
  - ถ้าผู้ยืมใช้แอพไม่ได้ เจ้าของกด "ยืนยันรับคืนเอง" ได้ (ต้องถ่ายรูป)
- **รูปหลักฐาน 4 ช่อง** (ส่งมอบ/คืน × เจ้าของ/ผู้ยืม) บันทึกแล้วแก้ไขหรือลบไม่ได้
- **แจ้งปัญหา** เรื่องเข้าแผงแอดมิน แอดมินเห็นแชทและรูปเฉพาะคำขอที่มีการแจ้งปัญหา และบันทึกผลกลับให้คู่กรณีเห็น
- กฎ Firestore ตรวจทุกขั้น: รหัสต้องถูก ต้องมีรูป สถิติคืนตรงเวลาและคะแนนรีวิวเพิ่มได้เฉพาะจากการคืน/รีวิวจริงเท่านั้น

## ความน่าเชื่อถือของบัญชี (ชุดที่ 2)

- **ยืนยันอีเมล** ก่อนลงของหรือขอยืม (บังคับใน security rules ด้วย `email_verified`) บัญชี Google ผ่านอัตโนมัติ มีป้าย ✔ ยืนยันแล้ว ข้างชื่อ
  - แนะนำ: Firebase Console → Authentication → Templates → Email address verification ตั้งภาษาเป็นไทย
- **รหัสผ่าน** อย่างน้อย 8 ตัว มีทั้งตัวอักษรและตัวเลข ห้ามตัวเลขล้วน พร้อมแถบวัดความแข็งแรง
- **ข้อมูลผู้ขอยืม** ในหน้าอนุมัติ: คะแนน, % คืนตรงเวลา, จำนวนครั้ง, ป้ายสมาชิกใหม่ และเคยคืนช้า
- **เงื่อนไขการยืม**: มูลค่า, มัดจำเงินสด, ยืมได้นานสุด (1-90 วัน), เงื่อนไขเพิ่มเติม ผู้ยืมต้องติ๊กยอมรับ ระบบเก็บสำเนาไว้ในคำขอ และ rules ตรวจว่าตรงกับของจริง

## เว็บจริง (Firebase Hosting)

แอพเปิดได้ที่ **https://yumkandai.web.app** (ฟรีบนแผน Spark)

อัปเดตเว็บหลังแก้โค้ด:
```
flutter build web --release
firebase deploy --only hosting --project yumkandai
```
ถ้าแก้ `firestore.rules` ด้วย: `firebase deploy --only firestore:rules --project yumkandai`

## ชุดที่ 3: ความเป็นส่วนตัว แจ้งเตือน และแชร์

- **นโยบายความเป็นส่วนตัว** (PDPA) ที่หน้าโปรไฟล์และหน้าสมัคร
- **ลบบัญชีเอง** ที่ โปรไฟล์ → ลบบัญชี (ยืนยันตัวตนอีกครั้ง ลบไม่ได้ถ้ายังมีการยืม-คืนค้าง)
  ลบโปรไฟล์ ของที่ลงไว้ แจ้งเตือน และคำขอที่รออนุมัติ เก็บประวัติที่เสร็จแล้วไว้เป็นหลักฐานของอีกฝ่าย
- **กระดิ่งแจ้งเตือน** มุมขวาบนหน้าแรก: คำขอใหม่ อนุมัติ/ปฏิเสธ ส่งมอบ คืนของ ข้อความ แจ้งปัญหา รีวิว และเตือนวันคืน
  (คู่กรณีเขียนแจ้งเตือนถึงกันโดยตรง ไม่ใช้ Cloud Functions)
- **แชร์ลิงก์ของ**: ลิงก์ `https://yumkandai.web.app/item/<id>` แชร์ลง LINE / แอพอื่น / คัดลอก เปิดแล้วเข้าหน้าของนั้นทันที
