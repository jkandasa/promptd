import 'package:flutter/material.dart';

import '../state/promptd_app_state.dart';
import '../widgets/common/app_ui.dart';

class ChangePasswordPage extends StatefulWidget {
  const ChangePasswordPage({super.key, required this.state});

  final PromptdAppState state;

  @override
  State<ChangePasswordPage> createState() => _ChangePasswordPageState();
}

class _ChangePasswordPageState extends State<ChangePasswordPage> {
  final _current = TextEditingController();
  final _next = TextEditingController();
  final _confirm = TextEditingController();
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _current.dispose();
    _next.dispose();
    _confirm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final compact = AppBreakpoints.isCompactWindow(context);
    final padding = compact ? AppSpacing.lg : AppSpacing.xl;

    return Scaffold(
      body: SafeArea(
        child: Center(
          // Scrollable so the card still fits once the soft keyboard opens.
          child: SingleChildScrollView(
            padding: EdgeInsets.all(padding),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Card(
                child: Padding(
                  padding: EdgeInsets.all(padding),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Change password',
                        style: theme.textTheme.headlineSmall,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        'The initial admin password must be changed before '
                        'continuing.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.mutedForeground,
                        ),
                      ),
                      const SizedBox(height: 20),
                      TextField(
                        controller: _current,
                        obscureText: true,
                        style: theme.textTheme.bodyLarge,
                        autofillHints: const [AutofillHints.password],
                        decoration: const InputDecoration(
                          labelText: 'Current password',
                          prefixIcon: Icon(Icons.lock_outline_rounded),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      TextField(
                        controller: _next,
                        obscureText: true,
                        style: theme.textTheme.bodyLarge,
                        autofillHints: const [AutofillHints.newPassword],
                        decoration: const InputDecoration(
                          labelText: 'New password',
                          prefixIcon: Icon(Icons.lock_reset_rounded),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      TextField(
                        controller: _confirm,
                        obscureText: true,
                        style: theme.textTheme.bodyLarge,
                        autofillHints: const [AutofillHints.newPassword],
                        onSubmitted: (_) => _save(),
                        decoration: const InputDecoration(
                          labelText: 'Confirm new password',
                          prefixIcon: Icon(Icons.lock_reset_rounded),
                        ),
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: AppSpacing.lg),
                        AppNotice(message: _error!, tone: AppTone.danger),
                      ],
                      const SizedBox(height: 20),
                      AppButton(
                        label: 'Update password',
                        icon: Icons.check_rounded,
                        onPressed: _save,
                        loading: _saving,
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      TextButton(
                        onPressed: _saving ? null : widget.state.logout,
                        child: const Text('Sign out'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _save() async {
    if (_next.text != _confirm.text) {
      setState(() => _error = 'New passwords do not match');
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.state.changePassword(
        currentPassword: _current.text,
        newPassword: _next.text,
      );
    } catch (err) {
      if (!mounted) return;
      setState(() => _error = err.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }
}
