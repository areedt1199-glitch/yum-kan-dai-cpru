import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../theme.dart';
import '../utils/constants.dart';

/// เรียกก่อนลงของหรือขอยืม: ถ้ายังไม่ยืนยันอีเมล จะเปิดหน้าต่างให้ยืนยันก่อน
Future<bool> ensureEmailVerified(BuildContext context) async {
  if (AuthService.isVerified) return true;
  final ok = await showDialog<bool>(
    context: context,
    builder: (_) => const _VerifyDialog(),
  );
  return ok == true;
}

class _VerifyDialog extends StatefulWidget {
  const _VerifyDialog();

  @override
  State<_VerifyDialog> createState() => _VerifyDialogState();
}

class _VerifyDialogState extends State<_VerifyDialog> {
  bool _busy = false;
  String? _message;

  Future<void> _resend() async {
    setState(() => _busy = true);
    try {
      await AuthService.sendVerification();
      _message = 'ส่งลิงก์ยืนยันใหม่แล้ว ตรวจกล่องจดหมาย (และโฟลเดอร์สแปม)';
    } catch (e) {
      _message = AuthService.errorMessage(e);
    }
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _check() async {
    setState(() => _busy = true);
    var ok = false;
    try {
      ok = await AuthService.refreshVerified();
    } catch (e) {
      debugPrint('refreshVerified failed: $e');
      if (!mounted) return;
      setState(() {
        _busy = false;
        _message = AuthService.errorMessage(e);
      });
      return;
    }
    if (!mounted) return;
    if (ok) {
      Navigator.pop(context, true);
      showSnack(context, 'ยืนยันอีเมลเรียบร้อย');
      return;
    }
    setState(() {
      _busy = false;
      _message = 'ยังไม่พบการยืนยัน กรุณากดลิงก์ในอีเมลก่อน แล้วลองอีกครั้ง';
    });
  }

  @override
  Widget build(BuildContext context) {
    final email = AuthService.currentUser?.email ?? '';
    return AlertDialog(
      icon: const Icon(
        Icons.mark_email_unread_rounded,
        color: AppColors.primary,
        size: 40,
      ),
      title: const Text('ยืนยันอีเมลก่อนใช้งาน'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'เพื่อความปลอดภัยของทุกคน ต้องยืนยันอีเมล $email '
            'ก่อนลงของหรือขอยืม เปิดอีเมลแล้วกดลิงก์ยืนยัน '
            'จากนั้นกด "ฉันยืนยันแล้ว"',
            textAlign: TextAlign.center,
          ),
          if (_message != null) ...[
            const SizedBox(height: 12),
            Text(
              _message!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.primaryDark,
              ),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : _resend,
          child: const Text('ส่งอีเมลอีกครั้ง'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(120, 44)),
          onPressed: _busy ? null : _check,
          child: const Text('ฉันยืนยันแล้ว'),
        ),
      ],
    );
  }
}

/// แถบเตือนบนหน้าแรก แสดงเฉพาะบัญชีที่ยังไม่ยืนยันอีเมล
class VerifyEmailBanner extends StatefulWidget {
  const VerifyEmailBanner({super.key});

  @override
  State<VerifyEmailBanner> createState() => _VerifyEmailBannerState();
}

class _VerifyEmailBannerState extends State<VerifyEmailBanner> {
  @override
  Widget build(BuildContext context) {
    if (AuthService.isVerified) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
      child: Material(
        color: AppColors.warning.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () async {
            await ensureEmailVerified(context);
            if (mounted) setState(() {});
          },
          child: const Padding(
            padding: EdgeInsets.all(12),
            child: Row(
              children: [
                Icon(Icons.mark_email_unread_rounded, color: AppColors.warning),
                SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'ยืนยันอีเมลเพื่อเริ่มลงของและขอยืม',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                Icon(Icons.chevron_right_rounded, color: AppColors.warning),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// ป้ายยืนยันแล้วเล็ก ๆ ต่อท้ายชื่อ
class VerifiedBadge extends StatelessWidget {
  final double size;
  final Color color;
  const VerifiedBadge({
    super.key,
    this.size = 16,
    this.color = AppColors.primary,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'ยืนยันอีเมลแล้ว',
      child: Icon(Icons.verified_rounded, size: size, color: color),
    );
  }
}
