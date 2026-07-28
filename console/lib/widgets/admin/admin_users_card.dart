import 'package:flutter/material.dart';

import '../../models/promptd_models.dart';
import '../../state/promptd_app_state.dart';
import '../common/api_keys_dialog.dart';
import '../common/app_ui.dart';
import 'admin_card.dart';

class AdminUsersCard extends StatefulWidget {
  const AdminUsersCard({super.key, required this.state, this.expand = false});

  final PromptdAppState state;
  final bool expand;

  @override
  State<AdminUsersCard> createState() => _AdminUsersCardState();
}

class _AdminUsersCardState extends State<AdminUsersCard> {
  final _filterCtrl = TextEditingController();
  String _filter = '';

  @override
  void dispose() {
    _filterCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final all = widget.state.adminAuthConfig.users;
    final users = _filter.isEmpty
        ? all
        : all.where((u) => u.id.toLowerCase().contains(_filter)).toList();

    return AdminCard(
      title: 'Users',
      icon: Icons.people_alt_outlined,
      expand: widget.expand,
      action: AppIconButton(
        icon: Icons.person_add_alt_1_rounded,
        tooltip: 'Create user',
        variant: AppIconButtonVariant.tonal,
        onPressed: () => _showUserDialog(context),
      ),
      filter: AdminFilterField(
        controller: _filterCtrl,
        hint: 'Filter users…',
        onChanged: (v) => setState(() => _filter = v.trim().toLowerCase()),
      ),
      emptyMessage: all.isEmpty ? 'No users' : 'No matches for "$_filter"',
      children: [
        for (final user in users)
          AdminListRow(
            title: user.id,
            subtitle: _userSubtitle(user),
            badges: [
              if (user.disabled)
                const AppPill(label: 'Disabled', tone: AppTone.neutral),
              if (user.mustChangePassword)
                const AppPill(label: 'Change password', tone: AppTone.warning),
            ],
            actions: [
              AppIconButton(
                icon: Icons.key_outlined,
                tooltip: 'API Keys',
                badgeCount: user.apiKeys.length,
                onPressed: () => _showApiKeysDialog(context, user),
              ),
              AppIconButton(
                icon: Icons.edit_outlined,
                tooltip: 'Edit',
                onPressed: () => _showUserDialog(context, user: user),
              ),
              AppIconButton(
                icon: Icons.delete_outline_rounded,
                tooltip: 'Delete',
                onPressed: user.id == widget.state.me?.userId
                    ? null
                    : () => _deleteUser(context, user.id),
              ),
            ],
          ),
      ],
    );
  }

  String _userSubtitle(AdminUser user) {
    final parts = [
      user.tenantId,
      if (user.roles.isNotEmpty) user.roles.join(', '),
    ];
    return parts.join(' · ');
  }

  Future<void> _showApiKeysDialog(BuildContext context, AdminUser user) async {
    await showDialog<void>(
      context: context,
      builder: (_) => ApiKeysDialog(
        title: 'API Keys',
        subtitle: user.id,
        listenable: widget.state,
        // Re-read from state so the list reflects generate/delete without
        // closing the dialog.
        keys: () => widget.state.adminAuthConfig.users
            .firstWhere((u) => u.id == user.id, orElse: () => user)
            .apiKeys,
        onGenerate: ({required description, required expiresAt}) =>
            widget.state.generateApiKey(
              user.id,
              description: description,
              expiresAt: expiresAt,
            ),
        onDelete: (key) => widget.state.deleteApiKey(user.id, key.id),
        onToggleDisabled: (key) => widget.state.updateApiKey(
          user.id,
          key.id,
          description: key.description,
          disabled: !key.disabled,
          expiresAt: key.expiresAt ?? '',
        ),
      ),
    );
  }

  Future<void> _deleteUser(BuildContext context, String id) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Delete user?',
      message: 'Delete "$id"?',
    );
    if (ok) await widget.state.deleteAdminUser(id);
  }

  Future<void> _showUserDialog(BuildContext context, {AdminUser? user}) async {
    final isCreate = user == null;
    final idCtrl = TextEditingController(text: user?.id ?? '');
    final tenantCtrl = TextEditingController(text: user?.tenantId ?? 'default');
    final passwordCtrl = TextEditingController();
    final selected = {...?user?.roles};
    var disabled = user?.disabled ?? false;
    var mustChangePassword = user?.mustChangePassword ?? false;
    var passwordVisible = false;

    final result = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) {
          final canSave = isCreate
              ? idCtrl.text.trim().isNotEmpty && passwordCtrl.text.isNotEmpty
              : true;
          return AppFormDialog(
            title: isCreate ? 'Create user' : 'Edit user',
            icon: Icons.person_outline_rounded,
            maxWidth: 460,
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              AppButton(
                label: 'Save',
                onPressed: canSave ? () => Navigator.pop(context, true) : null,
              ),
            ],
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TextField(
                  controller: idCtrl,
                  enabled: isCreate,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    labelText: 'User ID',
                    hintText: 'e.g. alice',
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                TextField(
                  controller: tenantCtrl,
                  decoration: const InputDecoration(labelText: 'Tenant'),
                ),
                const SizedBox(height: AppSpacing.md),
                TextField(
                  controller: passwordCtrl,
                  obscureText: !passwordVisible,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: isCreate
                        ? 'Password'
                        : 'New password (leave blank to keep)',
                    suffixIcon: IconButton(
                      mouseCursor: SystemMouseCursors.click,
                      icon: Icon(
                        passwordVisible
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                      ),
                      onPressed: () =>
                          setState(() => passwordVisible = !passwordVisible),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: disabled,
                  onChanged: (value) => setState(() => disabled = value),
                  title: const Text('Disabled'),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: mustChangePassword,
                  onChanged: (value) =>
                      setState(() => mustChangePassword = value),
                  title: const Text('Require password change on next login'),
                ),
                const SizedBox(height: AppSpacing.sm),
                const AdminFormSectionLabel('Roles'),
                const SizedBox(height: 6),
                if (widget.state.adminAuthConfig.roles.isEmpty)
                  const Text('No roles defined')
                else
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.xs,
                    children: [
                      for (final role in widget.state.adminAuthConfig.roles)
                        AppFilterChip(
                          label: role.name,
                          selected: selected.contains(role.name),
                          onSelected: (value) => setState(
                            () => value
                                ? selected.add(role.name)
                                : selected.remove(role.name),
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          );
        },
      ),
    );

    if (result == true) {
      await widget.state.saveAdminUser(
        id: idCtrl.text.trim(),
        tenantId: tenantCtrl.text.trim(),
        roles: selected.toList()..sort(),
        disabled: disabled,
        mustChangePassword: mustChangePassword,
        password: passwordCtrl.text,
      );
    }
  }
}
