import 'package:flutter/material.dart';
import '../services/api_service.dart';
import 'theme.dart';

/// Optional dialog allowing any authenticated user to replace their password.
Future<void> showChangePasswordDialog(BuildContext context) async {
  await showDialog<void>(
    context: context,
    builder: (ctx) => const _ChangePasswordDialog(),
  );
}

class _ChangePasswordDialog extends StatefulWidget {
  const _ChangePasswordDialog();

  @override
  State<_ChangePasswordDialog> createState() => _ChangePasswordDialogState();
}

class _ChangePasswordDialogState extends State<_ChangePasswordDialog> {
  final _oldCtrl = TextEditingController();
  final _newCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  bool _obscureOld = true;
  bool _obscureNew = true;
  bool _obscureConfirm = true;
  bool _submitting = false;
  String? _error;

  @override
  void dispose() {
    _oldCtrl.dispose();
    _newCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final oldPwd = _oldCtrl.text;
    final newPwd = _newCtrl.text;
    final confirmPwd = _confirmCtrl.text;

    if (oldPwd.isEmpty) {
      setState(() => _error = 'Enter your current password.');
      return;
    }
    if (newPwd.length < 8) {
      setState(() => _error = 'New password must be at least 8 characters.');
      return;
    }
    if (newPwd != confirmPwd) {
      setState(() => _error = 'New passwords do not match.');
      return;
    }
    if (newPwd == oldPwd) {
      setState(() => _error = 'New password must differ from current password.');
      return;
    }

    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      await ApiService.changePassword(oldPwd, newPwd);
      if (!mounted) return;
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Password changed successfully.'),
          backgroundColor: DS.emerald,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  InputDecoration _decoration(String label, bool obscure, VoidCallback toggle) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: DS.textSecondary, fontSize: 13),
      filled: true,
      fillColor: DS.bg,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(DS.r10),
        borderSide: const BorderSide(color: DS.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(DS.r10),
        borderSide: const BorderSide(color: DS.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(DS.r10),
        borderSide: const BorderSide(color: DS.primary),
      ),
      suffixIcon: IconButton(
        icon: Icon(
          obscure ? Icons.visibility_off_outlined : Icons.visibility_outlined,
          size: 18,
          color: DS.textMuted,
        ),
        onPressed: toggle,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: DS.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(DS.r12),
        side: const BorderSide(color: DS.border),
      ),
      title: const Text(
        'Change Password',
        style: TextStyle(color: DS.textPrimary, fontSize: 18, fontWeight: FontWeight.w600),
      ),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Optional: replace your temporary or current password.',
              style: TextStyle(color: DS.textSecondary, fontSize: 12),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _oldCtrl,
              obscureText: _obscureOld,
              style: const TextStyle(color: DS.textPrimary, fontSize: 14),
              decoration: _decoration(
                'Current Password',
                _obscureOld,
                () => setState(() => _obscureOld = !_obscureOld),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _newCtrl,
              obscureText: _obscureNew,
              style: const TextStyle(color: DS.textPrimary, fontSize: 14),
              decoration: _decoration(
                'New Password (min 8 chars)',
                _obscureNew,
                () => setState(() => _obscureNew = !_obscureNew),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _confirmCtrl,
              obscureText: _obscureConfirm,
              style: const TextStyle(color: DS.textPrimary, fontSize: 14),
              decoration: _decoration(
                'Confirm New Password',
                _obscureConfirm,
                () => setState(() => _obscureConfirm = !_obscureConfirm),
              ),
              onSubmitted: (_) => _submitting ? null : _submit(),
            ),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  _error!,
                  style: const TextStyle(color: DS.rose, fontSize: 12),
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _submitting ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel', style: TextStyle(color: DS.textSecondary)),
        ),
        ElevatedButton(
          onPressed: _submitting ? null : _submit,
          style: ElevatedButton.styleFrom(
            backgroundColor: DS.primarySolid,
            foregroundColor: Colors.white,
          ),
          child: _submitting
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                )
              : const Text('Update Password'),
        ),
      ],
    );
  }
}
