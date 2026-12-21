import 'package:flutter/material.dart';

import '../../services/auth_service.dart';
import '../../utils/constants.dart';
import '../../theme.dart';
import '../legal/privacy_policy_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _obscure = true;
  bool _accepted = false;
  bool _loading = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _register() async {
    if (!_formKey.currentState!.validate()) return;
    if (!_accepted) {
      showSnack(context, 'กรุณายอมรับกติกาการใช้งานก่อน', error: true);
      return;
    }
    setState(() => _loading = true);
    try {
      await AuthService.registerWithEmail(
        name: _name.text,
        email: _email.text,
        password: _password.text,
      );
      if (mounted) {
        Navigator.of(context).popUntil((r) => r.isFirst);
        showSnack(
          context,
          'สมัครสำเร็จ ส่งลิงก์ยืนยันไปที่อีเมลแล้ว กรุณายืนยันก่อนลงของหรือขอยืม',
        );
      }
    } catch (e) {
      if (mounted) {
        showSnack(context, AuthService.errorMessage(e), error: true);
        setState(() => _loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('สมัครสมาชิก')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'เริ่มแบ่งปันกับเพื่อนบ้าน',
                  style: TextStyle(fontSize: 22, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 4),
                const Text(
                  'สร้างบัญชีเพื่อลงของให้ยืม หรือขอยืมของจากคนใกล้ตัว',
                  style: TextStyle(color: AppColors.textMuted),
                ),
                const SizedBox(height: 24),
                TextFormField(
                  controller: _name,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'ชื่อที่แสดง',
                    prefixIcon: Icon(Icons.person_outline),
                  ),
                  validator: (v) => (v == null || v.trim().length < 2)
                      ? 'กรุณากรอกชื่ออย่างน้อย 2 ตัวอักษร'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(
                    labelText: 'อีเมล',
                    prefixIcon: Icon(Icons.email_outlined),
                  ),
                  validator: (v) => (v == null || !v.contains('@'))
                      ? 'กรุณากรอกอีเมลให้ถูกต้อง'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _password,
                  obscureText: _obscure,
                  textInputAction: TextInputAction.next,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: 'รหัสผ่าน',
                    helperText: 'อย่างน้อย 8 ตัว มีทั้งตัวอักษรและตัวเลข',
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscure
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                      onPressed: () => setState(() => _obscure = !_obscure),
                    ),
                  ),
                  validator: passwordProblem,
                ),
                const SizedBox(height: 8),
                _PasswordStrength(password: _password.text),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _confirm,
                  obscureText: _obscure,
                  decoration: const InputDecoration(
                    labelText: 'ยืนยันรหัสผ่าน',
                    prefixIcon: Icon(Icons.lock_reset_outlined),
                  ),
                  validator: (v) =>
                      v != _password.text ? 'รหัสผ่านไม่ตรงกัน' : null,
                ),
                const SizedBox(height: 12),
                CheckboxListTile(
                  value: _accepted,
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  onChanged: (v) => setState(() => _accepted = v ?? false),
                  title: const Text(
                    'ฉันจะไม่ลงของผิดกฎหมายหรือของอันตราย '
                    'จะดูแล-คืนของตามกำหนด และยอมรับนโยบายความเป็นส่วนตัว',
                    style: TextStyle(fontSize: 14),
                  ),
                ),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () => PrivacyPolicyScreen.open(context),
                    icon: const Icon(Icons.privacy_tip_outlined, size: 18),
                    label: const Text('อ่านนโยบายความเป็นส่วนตัว'),
                  ),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: _loading ? null : _register,
                  child: _loading
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.4,
                            color: Colors.white,
                          ),
                        )
                      : const Text('สมัครสมาชิก'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// ตรวจความแข็งแรงของรหัสผ่าน คืนข้อความปัญหา หรือ null ถ้าผ่าน
String? passwordProblem(String? v) {
  final p = v ?? '';
  if (p.length < 8) return 'รหัสผ่านต้องมีอย่างน้อย 8 ตัว';
  if (RegExp(r'^[0-9]+$').hasMatch(p)) {
    return 'ห้ามใช้ตัวเลขล้วน (เช่น เบอร์โทรหรือวันเกิด)';
  }
  if (!RegExp(r'[0-9]').hasMatch(p) || !RegExp(r'[A-Za-zก-๙]').hasMatch(p)) {
    return 'ต้องมีทั้งตัวอักษรและตัวเลข';
  }
  return null;
}

class _PasswordStrength extends StatelessWidget {
  final String password;
  const _PasswordStrength({required this.password});

  int get _score {
    var score = 0;
    if (password.length >= 8) score++;
    if (password.length >= 12) score++;
    if (RegExp(r'[0-9]').hasMatch(password) &&
        RegExp(r'[A-Za-zก-๙]').hasMatch(password)) {
      score++;
    }
    if (RegExp(r'[A-Z]').hasMatch(password) &&
        RegExp(r'[a-z]').hasMatch(password)) {
      score++;
    }
    if (RegExp(r'[^A-Za-z0-9ก-๙]').hasMatch(password)) score++;
    if (RegExp(r'^[0-9]+$').hasMatch(password)) score = 0;
    return score.clamp(0, 4);
  }

  @override
  Widget build(BuildContext context) {
    if (password.isEmpty) return const SizedBox.shrink();
    final score = _score;
    const labels = ['อ่อนมาก', 'อ่อน', 'พอใช้', 'ดี', 'แข็งแรง'];
    const colors = [
      AppColors.danger,
      AppColors.danger,
      AppColors.warning,
      AppColors.primary,
      Color(0xFF0E9F6E),
    ];
    return Row(
      children: [
        Expanded(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: (score + 1) / 5,
              minHeight: 6,
              color: colors[score],
              backgroundColor: AppColors.border,
            ),
          ),
        ),
        const SizedBox(width: 10),
        Text(
          'ความแข็งแรง: ${labels[score]}',
          style: TextStyle(fontSize: 12, color: colors[score]),
        ),
      ],
    );
  }
}
