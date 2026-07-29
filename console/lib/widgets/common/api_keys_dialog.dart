import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/promptd_models.dart';
import '../../theme/app_theme.dart';
import 'app_ui.dart';

/// API-key management, shared by the admin "user → API keys" dialog and the
/// signed-in user's own "My API Keys" dialog.
///
/// Those two screens were ~380 lines of near-identical copy-paste that had
/// already drifted (one used [showConfirmDialog], the other an inline
/// `AlertDialog`). Both now drive this widget through callbacks.
class ApiKeysDialog extends StatefulWidget {
  const ApiKeysDialog({
    super.key,
    required this.title,
    required this.subtitle,
    required this.listenable,
    required this.keys,
    required this.onGenerate,
    required this.onDelete,
    required this.onToggleDisabled,
  });

  final String title;

  /// Owning user id, shown under the title.
  final String subtitle;

  /// Rebuild trigger — usually the app state, so the list reflects mutations.
  final Listenable listenable;

  /// Reads the current keys. Called on every rebuild rather than captured, so
  /// the list stays live after a generate/delete.
  final List<ApiKey> Function() keys;

  final Future<({ApiKey key, String token})> Function({
    required String description,
    required String expiresAt,
  })
  onGenerate;
  final Future<void> Function(ApiKey key) onDelete;
  final Future<void> Function(ApiKey key) onToggleDisabled;

  @override
  State<ApiKeysDialog> createState() => _ApiKeysDialogState();
}

class _ApiKeysDialogState extends State<ApiKeysDialog> {
  bool _loading = false;
  String? _error;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.listenable,
      builder: (context, _) {
        final keys = widget.keys();
        return AppFormDialog(
          title: widget.title,
          subtitle: widget.subtitle,
          icon: Icons.key_outlined,
          scrollable: false,
          bodyPadding: EdgeInsets.zero,
          maxWidth: 580,
          actions: [
            AppButton(
              label: 'Generate new API key',
              icon: Icons.add_rounded,
              onPressed: () => _generateKey(context),
              loading: _loading,
            ),
          ],
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.lg,
                    AppSpacing.md,
                    AppSpacing.lg,
                    0,
                  ),
                  child: AppNotice(message: _error!, tone: AppTone.danger),
                ),
              Flexible(
                child: keys.isEmpty
                    ? const AppEmptyState(
                        title: 'No API keys yet',
                        message: 'Generate a key to authenticate API clients.',
                        icon: Icons.key_off_outlined,
                      )
                    : ListView.separated(
                        shrinkWrap: true,
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                          vertical: AppSpacing.sm,
                        ),
                        itemCount: keys.length,
                        separatorBuilder: (_, _) => const Divider(height: 1),
                        itemBuilder: (_, i) => ApiKeyTile(
                          key: ValueKey(keys[i].id),
                          apiKey: keys[i],
                          onDelete: () => _deleteKey(keys[i]),
                          onToggleDisabled: () => _toggleDisabled(keys[i]),
                        ),
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await action();
      if (mounted) setState(() => _loading = false);
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = e.toString();
        });
      }
    }
  }

  Future<void> _generateKey(BuildContext context) async {
    final request = await showGenerateApiKeyDialog(context);
    if (request == null || !mounted) return;

    String? token;
    await _run(() async {
      final generated = await widget.onGenerate(
        description: request.description,
        expiresAt: request.expiresAt,
      );
      token = generated.token;
    });

    final issued = token;
    if (issued == null || !context.mounted) return;
    await showApiKeyGeneratedDialog(context, issued);
  }

  Future<void> _deleteKey(ApiKey key) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete API key?',
      message:
          'Key "${key.description.isNotEmpty ? key.description : key.id}" '
          'will be permanently deleted and can no longer be used.',
      confirmIcon: Icons.delete_outline_rounded,
    );
    if (!confirmed || !mounted) return;
    await _run(() => widget.onDelete(key));
  }

  Future<void> _toggleDisabled(ApiKey key) =>
      _run(() => widget.onToggleDisabled(key));
}

class ApiKeyTile extends StatelessWidget {
  const ApiKeyTile({
    super.key,
    required this.apiKey,
    required this.onDelete,
    required this.onToggleDisabled,
  });

  final ApiKey apiKey;
  final VoidCallback onDelete;
  final VoidCallback onToggleDisabled;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isExpired = apiKey.isExpired;
    final statusTone = isExpired
        ? AppTone.danger
        : apiKey.disabled
        ? AppTone.neutral
        : AppTone.success;
    final statusLabel = isExpired
        ? 'Expired'
        : apiKey.disabled
        ? 'Disabled'
        : 'Active';

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2, right: AppSpacing.md),
            child: Icon(
              Icons.vpn_key_outlined,
              color: apiKey.isActive
                  ? theme.colorScheme.primary
                  : theme.subtleForeground,
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  apiKey.description.isNotEmpty
                      ? apiKey.description
                      : apiKey.id,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'ID: ${apiKey.id}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontFamily: AppTheme.codeFontFamily,
                    color: theme.mutedForeground,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.xs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    AppPill(label: statusLabel, tone: statusTone),
                    if (apiKey.createdAt != null)
                      AppMetaText(
                        value: 'Created ${appFormatIsoDate(apiKey.createdAt)}',
                      ),
                    if (apiKey.expiresAt?.isNotEmpty == true)
                      Text(
                        'Expires ${appFormatIsoDate(apiKey.expiresAt)}',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: isExpired
                              ? theme.colorScheme.error
                              : theme.mutedForeground,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          PopupMenuButton<String>(
            tooltip: 'Key actions',
            style: const ButtonStyle(
              mouseCursor: WidgetStatePropertyAll(
                WidgetStateMouseCursor.clickable,
              ),
            ),
            onSelected: (v) {
              if (v == 'toggle') onToggleDisabled();
              if (v == 'delete') onDelete();
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                value: 'toggle',
                mouseCursor: WidgetStateMouseCursor.clickable,
                child: Row(
                  children: [
                    Icon(
                      apiKey.disabled
                          ? Icons.check_circle_outline
                          : Icons.block_outlined,
                    ),
                    const SizedBox(width: 10),
                    Text(apiKey.disabled ? 'Enable' : 'Disable'),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'delete',
                mouseCursor: WidgetStateMouseCursor.clickable,
                child: Row(
                  children: [
                    Icon(
                      Icons.delete_outline_rounded,
                      color: theme.colorScheme.error,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      'Delete',
                      style: TextStyle(color: theme.colorScheme.error),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

Future<({String description, String expiresAt})?> showGenerateApiKeyDialog(
  BuildContext context,
) {
  return showDialog<({String description, String expiresAt})>(
    context: context,
    builder: (_) => const _GenerateApiKeyDialog(),
  );
}

Future<void> showApiKeyGeneratedDialog(BuildContext context, String token) {
  return showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _ApiKeyGeneratedDialog(token: token),
  );
}

class _GenerateApiKeyDialog extends StatefulWidget {
  const _GenerateApiKeyDialog();

  @override
  State<_GenerateApiKeyDialog> createState() => _GenerateApiKeyDialogState();
}

class _GenerateApiKeyDialogState extends State<_GenerateApiKeyDialog> {
  final _descCtrl = TextEditingController();
  DateTime? _expiryDate;
  TimeOfDay? _expiryTime;

  @override
  void dispose() {
    _descCtrl.dispose();
    super.dispose();
  }

  String get _expiresAt {
    if (_expiryDate == null) return '';
    final t = _expiryTime ?? const TimeOfDay(hour: 23, minute: 59);
    return DateTime.utc(
      _expiryDate!.year,
      _expiryDate!.month,
      _expiryDate!.day,
      t.hour,
      t.minute,
    ).toIso8601String();
  }

  String get _expiryLabel {
    if (_expiryDate == null) return 'No expiry (never expires)';
    final t = _expiryTime ?? const TimeOfDay(hour: 23, minute: 59);
    final h = t.hour.toString().padLeft(2, '0');
    final m = t.minute.toString().padLeft(2, '0');
    return '${appFormatDate(_expiryDate)}  $h:$m UTC';
  }

  Future<void> _pickExpiry() async {
    final now = DateTime.now();
    final date = await showDatePicker(
      context: context,
      initialDate: _expiryDate ?? now.add(const Duration(days: 365)),
      firstDate: now,
      lastDate: DateTime(now.year + 10),
      helpText: 'Select expiry date',
    );
    if (date == null || !mounted) return;

    final time = await showTimePicker(
      context: context,
      initialTime: _expiryTime ?? const TimeOfDay(hour: 23, minute: 59),
      helpText: 'Select expiry time (UTC)',
    );
    if (!mounted) return;
    setState(() {
      _expiryDate = date;
      _expiryTime = time;
    });
  }

  void _clearExpiry() => setState(() {
    _expiryDate = null;
    _expiryTime = null;
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final hasExpiry = _expiryDate != null;

    return AppFormDialog(
      title: 'Generate API key',
      icon: Icons.key_rounded,
      maxWidth: 460,
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(null),
          child: const Text('Cancel'),
        ),
        AppButton(
          label: 'Generate',
          onPressed: () => Navigator.of(
            context,
          ).pop((description: _descCtrl.text.trim(), expiresAt: _expiresAt)),
        ),
      ],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _descCtrl,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Description (optional)',
              hintText: 'e.g. CI pipeline, production bot',
            ),
          ),
          const SizedBox(height: AppSpacing.lg),
          Text('Expiry', style: theme.textTheme.labelMedium),
          const SizedBox(height: 6),
          InkWell(
            mouseCursor: SystemMouseCursors.click,
            borderRadius: AppRadius.mdAll,
            onTap: _pickExpiry,
            child: InputDecorator(
              decoration: InputDecoration(
                prefixIcon: const Icon(Icons.calendar_month_outlined),
                suffixIcon: hasExpiry
                    ? IconButton(
                        mouseCursor: SystemMouseCursors.click,
                        tooltip: 'Clear expiry',
                        icon: const Icon(Icons.clear_rounded),
                        onPressed: _clearExpiry,
                      )
                    : const Icon(Icons.arrow_drop_down_rounded),
              ),
              child: Text(
                _expiryLabel,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: hasExpiry
                      ? theme.colorScheme.onSurface
                      : theme.subtleForeground,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ApiKeyGeneratedDialog extends StatefulWidget {
  const _ApiKeyGeneratedDialog({required this.token});

  final String token;

  @override
  State<_ApiKeyGeneratedDialog> createState() => _ApiKeyGeneratedDialogState();
}

class _ApiKeyGeneratedDialogState extends State<_ApiKeyGeneratedDialog> {
  bool _copied = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return AppFormDialog(
      title: 'Copy your API key now',
      icon: Icons.warning_amber_rounded,
      maxWidth: 520,
      actions: [
        AppButton(
          label: "I've copied the key",
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const AppNotice(
            tone: AppTone.danger,
            message:
                'This key is shown only once and cannot be retrieved again. '
                'Store it securely before closing this dialog.',
          ),
          const SizedBox(height: AppSpacing.lg),
          Text('API Key', style: theme.textTheme.labelMedium),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.fromLTRB(AppSpacing.md, 10, 4, 10),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
              borderRadius: AppRadius.smAll,
              border: Border.all(color: theme.colorScheme.outlineVariant),
            ),
            child: Row(
              children: [
                Expanded(
                  child: AppSelectableText(
                    widget.token,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontFamily: AppTheme.codeFontFamily,
                    ),
                  ),
                ),
                AppIconButton(
                  icon: _copied
                      ? Icons.check_circle_outline
                      : Icons.copy_outlined,
                  tooltip: _copied ? 'Copied!' : 'Copy',
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: widget.token));
                    setState(() => _copied = true);
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Use this key as a Bearer token:\n'
            'Authorization: Bearer ${widget.token}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.mutedForeground,
              fontFamily: AppTheme.codeFontFamily,
            ),
          ),
        ],
      ),
    );
  }
}
