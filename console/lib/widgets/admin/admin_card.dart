import 'package:flutter/material.dart';

import '../common/app_ui.dart';

class AdminCard extends StatelessWidget {
  const AdminCard({
    super.key,
    required this.title,
    required this.icon,
    required this.action,
    required this.children,
    this.filter,
    this.emptyMessage = 'No records',
    this.expand = false,
  });

  final String title;
  final IconData icon;
  final Widget action;
  final List<Widget> children;
  final Widget? filter;
  final String emptyMessage;

  /// Fill the available height with an internally scrolling list.
  ///
  /// Only safe when the card has a bounded height (the side-by-side desktop
  /// layout). On phones the cards stack inside one page-level scroll view, so
  /// this stays false — a scrollable inside a scrollable fights the gesture
  /// recognizer and makes the rows nearly unusable on touch.
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final rows = children.isEmpty
        ? _EmptyRows(message: emptyMessage)
        : expand
        ? ListView(padding: EdgeInsets.zero, children: children)
        : Column(mainAxisSize: MainAxisSize.min, children: children);

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.md),
      child: AppSurface(
        padding: const EdgeInsets.all(AppSpacing.lg),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
          children: [
            Row(
              children: [
                Icon(icon, color: Theme.of(context).colorScheme.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                action,
              ],
            ),
            if (filter != null) ...[const SizedBox(height: 10), filter!],
            const SizedBox(height: AppSpacing.sm),
            if (expand) Expanded(child: rows) else rows,
          ],
        ),
      ),
    );
  }
}

class _EmptyRows extends StatelessWidget {
  const _EmptyRows({required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
      child: Text(
        message,
        style: theme.textTheme.bodyMedium?.copyWith(
          color: theme.subtleForeground,
        ),
      ),
    );
  }
}

/// Filter field for an [AdminCard]. Thin wrapper over [AppSearchField] so the
/// admin cards search exactly like the tools and scheduler panels.
class AdminFilterField extends StatelessWidget {
  const AdminFilterField({
    super.key,
    required this.controller,
    required this.hint,
    required this.onChanged,
  });

  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    return AppSearchField(
      controller: controller,
      hint: hint,
      dense: true,
      onChanged: () => onChanged(controller.text),
    );
  }
}

/// Retained as a name the admin dialogs already use; [AppGroupLabel] owns the
/// styling so form sections match the rest of the console.
class AdminFormSectionLabel extends StatelessWidget {
  const AdminFormSectionLabel(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) => AppGroupLabel(label);
}

/// Row layout shared by the users / roles / prompts lists.
///
/// A plain `ListTile` with a `trailing: Wrap(...)` of three icon buttons
/// squeezed the title to a few characters on a phone; this moves the actions
/// onto their own line when the card is narrow.
class AdminListRow extends StatelessWidget {
  const AdminListRow({
    super.key,
    required this.title,
    required this.subtitle,
    required this.actions,
    this.badges = const [],
  });

  final String title;
  final String subtitle;
  final List<Widget> actions;
  final List<Widget> badges;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final stack =
            AppBreakpoints.classify(constraints.maxWidth) ==
            AppWidthClass.compact;
        final copy = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
            if (subtitle.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.mutedForeground,
                ),
              ),
            ],
            if (badges.isNotEmpty) ...[
              const SizedBox(height: 6),
              Wrap(
                spacing: AppSpacing.xs,
                runSpacing: AppSpacing.xs,
                children: badges,
              ),
            ],
          ],
        );
        final actionRow = Row(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.end,
          children: actions,
        );

        return Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
          child: stack
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    copy,
                    Align(alignment: Alignment.centerRight, child: actionRow),
                  ],
                )
              : Row(
                  children: [
                    Expanded(child: copy),
                    const SizedBox(width: AppSpacing.sm),
                    actionRow,
                  ],
                ),
        );
      },
    );
  }
}
