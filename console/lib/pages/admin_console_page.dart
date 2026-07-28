import 'package:flutter/material.dart';

import '../state/promptd_app_state.dart';
import '../widgets/admin/admin_prompts_card.dart';
import '../widgets/admin/admin_roles_card.dart';
import '../widgets/admin/admin_users_card.dart';
import '../widgets/common/app_ui.dart';

class AdminConsolePage extends StatefulWidget {
  const AdminConsolePage({super.key, required this.state});

  final PromptdAppState state;

  @override
  State<AdminConsolePage> createState() => _AdminConsolePageState();
}

class _AdminConsolePageState extends State<AdminConsolePage> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.state.refreshAdminData();
    });
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final widthClass = AppBreakpoints.classify(constraints.maxWidth);
        final stacked = widthClass.index <= AppWidthClass.medium.index;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AppSectionHeader(
              title: 'Admin',
              subtitle: 'Manage users, roles, and system prompts.',
              compact: widthClass == AppWidthClass.compact,
              actions: AppRefreshButton(
                loading: widget.state.loadingData,
                onRefresh: widget.state.refreshAdminData,
              ),
            ),
            const SizedBox(height: AppSpacing.lg),
            Expanded(
              child: stacked
                  ? RefreshIndicator(
                      onRefresh: widget.state.refreshAdminData,
                      child: ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: _sections(expand: false),
                      ),
                    )
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        for (final section in _sections(expand: true))
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.only(
                                right: AppSpacing.md,
                              ),
                              child: section,
                            ),
                          ),
                      ],
                    ),
            ),
          ],
        );
      },
    );
  }

  List<Widget> _sections({required bool expand}) => [
    AdminUsersCard(state: widget.state, expand: expand),
    AdminRolesCard(state: widget.state, expand: expand),
    AdminPromptsCard(state: widget.state, expand: expand),
  ];
}
