import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/firestore_service.dart';
import '../theme.dart';

String formatCode(String code) =>
    code.length == 6 ? '${code.substring(0, 3)} ${code.substring(3)}' : code;

/// การ์ดแสดงรหัสยืนยันของเรา (ซ่อนไว้จนกว่าจะแตะ กันคนแอบมอง)
class SecretCodeCard extends StatefulWidget {
  final String requestId;
  final String role;
  final String title;
  final String instruction;
  final String warning;

  const SecretCodeCard({
    super.key,
    required this.requestId,
    required this.role,
    required this.title,
    required this.instruction,
    required this.warning,
  });

  @override
  State<SecretCodeCard> createState() => _SecretCodeCardState();
}

class _SecretCodeCardState extends State<SecretCodeCard> {
  late final Stream<String?> _code;
  bool _visible = false;

  @override
  void initState() {
    super.initState();
    FirestoreService.ensureSecret(widget.requestId, widget.role);
    _code = FirestoreService.secretStream(widget.requestId, widget.role);
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      color: AppColors.info.withValues(alpha: 0.12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.password_rounded, color: AppColors.info),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    widget.title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            StreamBuilder<String?>(
              stream: _code,
              builder: (context, snap) {
                final code = snap.data;
                return Material(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(14),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: code == null
                        ? null
                        : () => setState(() => _visible = !_visible),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            code == null
                                ? 'กำลังสร้างรหัส...'
                                : _visible
                                ? formatCode(code)
                                : '••• •••',
                            style: TextStyle(
                              fontSize: code == null ? 16 : 32,
                              fontWeight: FontWeight.w700,
                              letterSpacing: code == null ? 0 : 4,
                              color: AppColors.info,
                            ),
                          ),
                          if (code != null) ...[
                            const SizedBox(width: 12),
                            Icon(
                              _visible
                                  ? Icons.visibility_off_rounded
                                  : Icons.visibility_rounded,
                              color: AppColors.textMuted,
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
            if (!_visible)
              const Padding(
                padding: EdgeInsets.only(top: 6),
                child: Center(
                  child: Text(
                    'แตะเพื่อแสดงรหัส',
                    style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                  ),
                ),
              ),
            const SizedBox(height: 10),
            Text(widget.instruction),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.warning_amber_rounded,
                  size: 18,
                  color: AppColors.warning,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    widget.warning,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.warning,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// ช่องกรอกรหัส 6 หลักที่ได้จากอีกฝ่าย
Future<String?> showCodeEntryDialog(
  BuildContext context, {
  required String title,
  required String message,
}) {
  return showDialog<String>(
    context: context,
    builder: (_) => _CodeEntryDialog(title: title, message: message),
  );
}

class _CodeEntryDialog extends StatefulWidget {
  final String title;
  final String message;

  const _CodeEntryDialog({required this.title, required this.message});

  @override
  State<_CodeEntryDialog> createState() => _CodeEntryDialogState();
}

class _CodeEntryDialogState extends State<_CodeEntryDialog> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool get _complete => _controller.text.length == 6;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(widget.message),
          const SizedBox(height: 16),
          TextField(
            controller: _controller,
            autofocus: true,
            keyboardType: TextInputType.number,
            textAlign: TextAlign.center,
            maxLength: 6,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            style: const TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.w700,
              letterSpacing: 10,
            ),
            decoration: const InputDecoration(
              hintText: '000000',
              counterText: '',
            ),
            onChanged: (_) => setState(() {}),
            onSubmitted: (v) {
              if (v.length == 6) Navigator.pop(context, v);
            },
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('ยกเลิก'),
        ),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(110, 44)),
          onPressed: _complete
              ? () => Navigator.pop(context, _controller.text)
              : null,
          child: const Text('ยืนยันรหัส'),
        ),
      ],
    );
  }
}
