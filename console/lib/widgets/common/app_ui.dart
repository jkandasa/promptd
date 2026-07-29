import 'package:flutter/material.dart';

import '../../theme/app_dimens.dart';
import '../../theme/app_theme.dart';

// Layout tokens travel with the widget kit: every file that imports app_ui.dart
// gets AppBreakpoints/AppSpacing/AppRadius/AppSizes without a second import.
export '../../theme/app_dimens.dart';

enum AppTone { neutral, primary, success, warning, danger }

/// The three secondary-foreground levels.
///
/// Call sites used to pick from nine different alpha values (0.28 … 0.88) over
/// `onSurface`, which dimmed light and dark by the same amount even though dark
/// text needs less dimming to read as secondary. These derive from
/// `onSurfaceVariant`, so each mode is tuned by the scheme.
extension AppForegroundTones on ThemeData {
  /// Secondary text: subtitles, descriptions, metadata, unselected controls.
  Color get mutedForeground => colorScheme.onSurfaceVariant;

  /// Tertiary text: timestamps, counts, placeholder copy.
  Color get subtleForeground =>
      colorScheme.onSurfaceVariant.withValues(alpha: 0.72);

  /// Decorative only: empty-state glyphs, inactive icons.
  Color get faintForeground =>
      colorScheme.onSurfaceVariant.withValues(alpha: 0.38);

  /// Fill for anything currently selected — nav destinations, segments, chips,
  /// selected list rows. Pair with [selectedForeground].
  Color get selectedFill => colorScheme.primaryContainer;

  /// Foreground on [selectedFill].
  Color get selectedForeground => colorScheme.onPrimaryContainer;
}

class AppSurface extends StatelessWidget {
  const AppSurface({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.radius,
    this.elevated = false,
    this.clip = Clip.none,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double? radius;
  final bool elevated;
  final Clip clip;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final borderRadius = BorderRadius.circular(radius ?? AppRadius.md);
    return Container(
      margin: margin,
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: borderRadius,
        border: Border.all(color: theme.colorScheme.outlineVariant),
        boxShadow: elevated
            ? [
                BoxShadow(
                  color: theme.shadowColor.withValues(alpha: 0.05),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ]
            : null,
      ),
      clipBehavior: clip,
      child: Padding(padding: padding ?? EdgeInsets.zero, child: child),
    );
  }
}

/// Page-level heading. Sits above a panel, never inside one — use
/// [AppPanelHeader] for the title bar of a card.
class AppSectionHeader extends StatelessWidget {
  const AppSectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.actions,
    this.compact = false,
  });

  final String title;
  final String? subtitle;
  final Widget? actions;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final copy = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: compact
              ? theme.textTheme.titleLarge
              : theme.textTheme.headlineSmall,
        ),
        if (subtitle?.isNotEmpty == true) ...[
          const SizedBox(height: 3),
          Text(
            subtitle!,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.mutedForeground,
            ),
          ),
        ],
      ],
    );

    if (actions == null) return copy;
    // Stays a single row at every width: dropping a lone icon button onto its
    // own line left it orphaned under the subtitle and cost 48dp of height on
    // a phone. Callers with a wide action cluster should build their own
    // header rather than relying on this stacking.
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(child: copy),
        const SizedBox(width: AppSpacing.md),
        // Not Flexible: a second flex child would split the leftover space and
        // leave the action floating mid-row instead of pinned right.
        actions!,
      ],
    );
  }
}

/// Label above a group of fields or list rows — the fourth and smallest level
/// of the title hierarchy (page → panel → row → group).
class AppGroupLabel extends StatelessWidget {
  const AppGroupLabel(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text(
      label,
      style: theme.textTheme.labelLarge?.copyWith(color: theme.mutedForeground),
    );
  }
}

/// Text that participates in the surrounding page selection.
///
/// Inside a [SelectionArea] this renders a plain [Text], so a drag runs
/// continuously across paragraphs and widgets the way it does on a web page.
/// A [SelectableText] would instead register its own independent selection,
/// which is why selecting used to stop dead at each block. Outside a
/// [SelectionArea] — dialogs live in their own route — it falls back to
/// [SelectableText] so the text stays selectable.
class AppSelectableText extends StatelessWidget {
  const AppSelectableText(this.data, {super.key, this.style, this.maxLines});

  final String data;
  final TextStyle? style;
  final int? maxLines;

  @override
  Widget build(BuildContext context) {
    if (SelectionContainer.maybeOf(context) != null) {
      return Text(data, style: style, maxLines: maxLines);
    }
    return SelectableText(data, style: style, maxLines: maxLines);
  }
}

/// Card chrome shared by every list/detail surface: header, optional toolbar,
/// scrollable body and optional footer, with the dividers and padding in the
/// same place each time.
class AppPanel extends StatelessWidget {
  const AppPanel({
    super.key,
    required this.body,
    this.header,
    this.toolbar,
    this.footer,
  });

  final Widget body;
  final Widget? header;
  final Widget? toolbar;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (header != null) ...[header!, const Divider(height: 1)],
          ?toolbar,
          Expanded(child: body),
          if (footer != null) ...[const Divider(height: 1), footer!],
        ],
      ),
    );
  }
}

/// Title bar of an [AppPanel]: name, a one-line count/summary, and actions.
class AppPanelHeader extends StatelessWidget {
  const AppPanelHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.actions = const [],
  });

  final String title;
  final String? subtitle;
  final Widget? leading;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < AppBreakpoints.compact;
        final horizontal = compact ? AppSpacing.md : AppSpacing.lg;
        return Padding(
          padding: EdgeInsets.fromLTRB(
            horizontal,
            AppSpacing.sm,
            actions.isEmpty ? horizontal : AppSpacing.sm,
            AppSpacing.sm,
          ),
          child: Row(
            children: [
              if (leading != null) ...[
                leading!,
                const SizedBox(width: AppSpacing.xs),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium,
                    ),
                    if (subtitle?.isNotEmpty == true) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.mutedForeground,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              if (actions.isNotEmpty) ...[
                const SizedBox(width: AppSpacing.sm),
                Row(mainAxisSize: MainAxisSize.min, children: actions),
              ],
            ],
          ),
        );
      },
    );
  }
}

class AppEmptyState extends StatelessWidget {
  const AppEmptyState({
    super.key,
    required this.title,
    this.message,
    this.icon = Icons.inbox_outlined,
    this.action,
  });

  final String title;
  final String? message;
  final IconData icon;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        // Always scrollable so a wrapping RefreshIndicator still responds to a
        // pull when the empty state is shorter than the viewport.
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(AppSpacing.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 54, color: theme.faintForeground),
            const SizedBox(height: AppSpacing.md),
            Text(
              title,
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
            if (message?.isNotEmpty == true) ...[
              const SizedBox(height: 6),
              Text(
                message!,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.mutedForeground,
                ),
              ),
            ],
            if (action != null) ...[
              const SizedBox(height: AppSpacing.lg),
              action!,
            ],
          ],
        ),
      ),
    );
  }
}

/// Filled status pill. Use for state words ("enabled", "Expired", "3 required").
class AppPill extends StatelessWidget {
  const AppPill({
    super.key,
    required this.label,
    this.icon,
    this.tone = AppTone.neutral,
    this.selected = false,
    this.compact = true,
  });

  final String label;
  final IconData? icon;
  final AppTone tone;
  final bool selected;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = appToneColor(theme, tone);
    final foreground = selected ? theme.selectedForeground : color;
    final background = selected
        ? theme.selectedFill
        : color.withValues(
            alpha: theme.brightness == Brightness.dark ? 0.18 : 0.10,
          );
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? AppSpacing.sm : 10,
        vertical: compact ? AppSpacing.xs : 6,
      ),
      decoration: BoxDecoration(
        color: background,
        borderRadius: AppRadius.pillAll,
        border: Border.all(
          color: selected
              ? theme.colorScheme.primary
              : appToneBorderColor(theme, tone),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: compact ? 13 : 15, color: foreground),
            const SizedBox(width: 5),
          ],
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: foreground,
              fontWeight: FontWeight.w600,
              height: 1.2,
            ),
          ),
        ],
      ),
    );
  }
}

/// Outlined metadata chip: an icon plus a value, optionally tappable.
///
/// Replaces the four one-off chip implementations that previously lived in the
/// tools page, the scheduler detail panel and the scheduler sort button.
class AppInfoChip extends StatelessWidget {
  const AppInfoChip({
    super.key,
    required this.label,
    this.icon,
    this.trailingIcon,
    this.maxWidth,
    this.mono = false,
    this.onTap,
  });

  final String label;
  final IconData? icon;
  final IconData? trailingIcon;
  final double? maxWidth;
  final bool mono;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final content = Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: AppRadius.pillAll,
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: theme.colorScheme.primary),
            const SizedBox(width: 5),
          ],
          ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: maxWidth ?? MediaQuery.sizeOf(context).width * 0.68,
            ),
            child: Text(
              label,
              overflow: TextOverflow.ellipsis,
              style: mono
                  ? theme.textTheme.bodySmall?.copyWith(
                      fontFamily: AppTheme.codeFontFamily,
                    )
                  : theme.textTheme.bodySmall,
            ),
          ),
          if (trailingIcon != null) ...[
            const SizedBox(width: 2),
            Icon(trailingIcon, size: 16, color: theme.mutedForeground),
          ],
        ],
      ),
    );

    if (onTap == null) return content;
    return InkWell(
      onTap: onTap,
      mouseCursor: SystemMouseCursors.click,
      borderRadius: AppRadius.pillAll,
      child: content,
    );
  }
}

/// `label: value` metadata line. Shared by the scheduler list and detail views.
class AppMetaText extends StatelessWidget {
  const AppMetaText({super.key, required this.value, this.label});

  final String value;
  final String? label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style = theme.textTheme.bodySmall?.copyWith(
      color: theme.mutedForeground,
    );
    if (label == null) {
      return Text(value, style: style, overflow: TextOverflow.ellipsis);
    }
    return RichText(
      overflow: TextOverflow.ellipsis,
      text: TextSpan(
        style: style,
        children: [
          TextSpan(
            text: '$label: ',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          TextSpan(text: value),
        ],
      ),
    );
  }
}

class AppChoiceChip extends StatelessWidget {
  const AppChoiceChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onSelected,
    this.count,
  });

  final String label;
  final bool selected;
  final VoidCallback onSelected;
  final int? count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ChoiceChip(
      showCheckmark: false,
      selected: selected,
      onSelected: (_) => onSelected(),
      mouseCursor: SystemMouseCursors.click,
      visualDensity: VisualDensity.compact,
      selectedColor: theme.selectedFill,
      backgroundColor: theme.colorScheme.surface,
      side: BorderSide(
        color: selected ? theme.colorScheme.primary : theme.colorScheme.outline,
      ),
      labelStyle: theme.textTheme.labelMedium?.copyWith(
        color: selected ? theme.selectedForeground : theme.mutedForeground,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
      ),
      label: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label),
          if (count != null) ...[
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(
                color: selected
                    ? theme.selectedForeground.withValues(alpha: 0.14)
                    : theme.colorScheme.surfaceContainerHighest,
                borderRadius: AppRadius.pillAll,
              ),
              child: Text(
                '$count',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: selected
                      ? theme.selectedForeground
                      : theme.mutedForeground,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class AppFilterChip extends StatelessWidget {
  const AppFilterChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onSelected,
  });

  final String label;
  final bool selected;
  final ValueChanged<bool> onSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return FilterChip(
      showCheckmark: false,
      selected: selected,
      onSelected: onSelected,
      mouseCursor: SystemMouseCursors.click,
      visualDensity: VisualDensity.compact,
      selectedColor: theme.selectedFill,
      backgroundColor: theme.colorScheme.surface,
      side: BorderSide(
        color: selected ? theme.colorScheme.primary : theme.colorScheme.outline,
      ),
      labelStyle: theme.textTheme.labelMedium?.copyWith(
        color: selected ? theme.selectedForeground : theme.mutedForeground,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
      ),
      label: Text(label),
    );
  }
}

class AppFilterOption<T> {
  const AppFilterOption({required this.value, required this.label, this.count});

  final T value;
  final String label;
  final int? count;
}

/// Mutually exclusive filter that renders as a [SegmentedButton] when there is
/// room and degrades to wrapped chips when there isn't. The tools catalog and
/// the schedule list previously each hand-rolled this.
class AppSegmentedFilter<T> extends StatelessWidget {
  const AppSegmentedFilter({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelected,
    this.chipThreshold = AppBreakpoints.compact,
  });

  final List<AppFilterOption<T>> options;
  final T selected;
  final ValueChanged<T> onSelected;

  /// Below this width the control switches from segments to chips.
  final double chipThreshold;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final useChips =
            constraints.hasBoundedWidth && constraints.maxWidth < chipThreshold;
        if (useChips) {
          return Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final option in options)
                AppChoiceChip(
                  label: option.label,
                  count: option.count,
                  selected: option.value == selected,
                  onSelected: () => onSelected(option.value),
                ),
            ],
          );
        }
        return SegmentedButton<T>(
          segments: [
            for (final option in options)
              ButtonSegment<T>(
                value: option.value,
                label: Text(
                  option.count == null
                      ? option.label
                      : '${option.label} (${option.count})',
                ),
              ),
          ],
          selected: {selected},
          onSelectionChanged: (value) => onSelected(value.first),
        );
      },
    );
  }
}

/// Search text field with a leading search icon and a trailing clear button.
class AppSearchField extends StatelessWidget {
  const AppSearchField({
    super.key,
    required this.controller,
    this.hint = 'Search…',
    this.onChanged,
    this.style,
    this.autofocus = false,
    this.dense = false,
  });

  final TextEditingController controller;
  final String hint;
  final VoidCallback? onChanged;
  final TextStyle? style;
  final bool autofocus;

  /// Tightens the field for use inside a card toolbar.
  final bool dense;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: controller,
      builder: (context, value, _) {
        return TextField(
          controller: controller,
          autofocus: autofocus,
          style: style,
          textInputAction: TextInputAction.search,
          decoration: InputDecoration(
            isDense: true,
            hintText: hint,
            contentPadding: dense
                ? const EdgeInsets.symmetric(horizontal: 12, vertical: 10)
                : null,
            prefixIcon: Icon(Icons.search_rounded, size: dense ? 18 : null),
            suffixIcon: value.text.isEmpty
                ? null
                : IconButton(
                    tooltip: 'Clear',
                    iconSize: 18,
                    mouseCursor: SystemMouseCursors.click,
                    onPressed: () {
                      controller.clear();
                      onChanged?.call();
                    },
                    icon: const Icon(Icons.close_rounded),
                  ),
          ),
          onChanged: (_) => onChanged?.call(),
        );
      },
    );
  }
}

enum AppIconButtonVariant { plain, tonal }

/// Icon button with a consistent touch target.
///
/// Material's bare [IconButton] shrinks below 48dp inside dense toolbars, which
/// made several controls hard to hit on a phone. This keeps the visual density
/// but guarantees the tap area.
class AppIconButton extends StatelessWidget {
  const AppIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.variant = AppIconButtonVariant.plain,
    this.loading = false,
    this.color,
    this.iconSize,
    this.badgeCount,
    this.dense = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final AppIconButtonVariant variant;
  final bool loading;
  final Color? color;
  final double? iconSize;

  /// Shows a count badge over the icon; hidden when null or zero.
  final int? badgeCount;

  /// Uses the 40dp dense target instead of 48dp. Only for tight toolbars that
  /// must fit several controls beside a field — a *tonal* button paints its
  /// whole target, so 48dp there reads as an oversized blob. Buttons must stay
  /// well-spaced when this is set.
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final target = dense || !AppBreakpoints.isTouchLayout(context)
        ? AppSizes.denseTarget
        : AppSizes.touchTarget;
    Widget child = loading
        ? const SizedBox.square(
            dimension: 18,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        : Icon(icon);
    if ((badgeCount ?? 0) > 0) {
      child = Badge(label: Text('$badgeCount'), child: child);
    }
    final effectiveOnPressed = loading ? null : onPressed;
    final constraints = BoxConstraints(minWidth: target, minHeight: target);

    if (variant == AppIconButtonVariant.tonal) {
      final theme = Theme.of(context);
      return IconButton.filledTonal(
        tooltip: tooltip,
        onPressed: effectiveOnPressed,
        mouseCursor: SystemMouseCursors.click,
        iconSize: iconSize,
        constraints: constraints,
        // M3's tonal default is secondaryContainer, which reads as a heavy
        // slate slug next to the violet nav indicator. Use the same brand
        // tint the selection language uses.
        style: IconButton.styleFrom(
          backgroundColor: theme.selectedFill,
          foregroundColor: theme.selectedForeground,
          disabledBackgroundColor: theme.colorScheme.onSurface.withValues(
            alpha: 0.08,
          ),
          disabledForegroundColor: theme.colorScheme.onSurface.withValues(
            alpha: 0.38,
          ),
        ),
        icon: child,
      );
    }
    return IconButton(
      tooltip: tooltip,
      onPressed: effectiveOnPressed,
      mouseCursor: SystemMouseCursors.click,
      color: color,
      iconSize: iconSize,
      constraints: constraints,
      icon: child,
    );
  }
}

/// Icon button that shows a loading spinner while [loading] is true.
class AppRefreshButton extends StatelessWidget {
  const AppRefreshButton({
    super.key,
    required this.loading,
    required this.onRefresh,
    this.tooltip = 'Refresh',
    this.filled = true,
  });

  final bool loading;
  final VoidCallback? onRefresh;
  final String tooltip;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    return AppIconButton(
      icon: Icons.refresh_rounded,
      tooltip: tooltip,
      loading: loading,
      onPressed: onRefresh,
      variant: filled ? AppIconButtonVariant.tonal : AppIconButtonVariant.plain,
    );
  }
}

class AppNotice extends StatelessWidget {
  const AppNotice({
    super.key,
    required this.message,
    this.tone = AppTone.neutral,
    this.icon,
    this.actionLabel,
    this.onAction,
    this.onDismiss,
  });

  final String message;
  final AppTone tone;
  final IconData? icon;

  /// Optional recovery action, e.g. "Retry" on a failed refresh.
  final String? actionLabel;
  final VoidCallback? onAction;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = appToneColor(theme, tone);
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        14,
        onDismiss == null ? 10 : 4,
        onDismiss == null ? 14 : 4,
        onDismiss == null ? 10 : 4,
      ),
      decoration: BoxDecoration(
        color: appToneFill(theme, tone),
        borderRadius: AppRadius.mdAll,
        border: Border.all(color: color.withValues(alpha: 0.30)),
      ),
      child: Row(
        crossAxisAlignment: onDismiss == null
            ? CrossAxisAlignment.start
            : CrossAxisAlignment.center,
        children: [
          Icon(icon ?? _toneIcon(tone), size: 17, color: color),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              message,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurface,
              ),
            ),
          ),
          if (onAction != null && actionLabel != null)
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(foregroundColor: color),
              child: Text(actionLabel!),
            ),
          if (onDismiss != null)
            AppIconButton(
              icon: Icons.close_rounded,
              tooltip: 'Dismiss',
              iconSize: 18,
              dense: true,
              color: color,
              onPressed: onDismiss,
            ),
        ],
      ),
    );
  }

  IconData _toneIcon(AppTone tone) {
    return switch (tone) {
      AppTone.success => Icons.check_circle_outline_rounded,
      AppTone.warning => Icons.info_outline_rounded,
      AppTone.danger => Icons.error_outline_rounded,
      AppTone.primary => Icons.info_outline_rounded,
      AppTone.neutral => Icons.info_outline_rounded,
    };
  }
}

/// A button that shows an inline spinner when [loading] is true and disables
/// itself. Use [icon] for an icon-prefixed [FilledButton]; omit it for a
/// text-only button. Set [destructive] for error-colored actions.
class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.loading = false,
    this.destructive = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool loading;
  final bool destructive;

  static const _spinner = SizedBox.square(
    dimension: 16,
    child: CircularProgressIndicator(strokeWidth: 2),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final effectiveOnPressed = loading ? null : onPressed;
    final effectiveIcon = loading
        ? _spinner
        : (icon != null ? Icon(icon) : null);

    final style = destructive
        ? FilledButton.styleFrom(
            backgroundColor: theme.colorScheme.error,
            foregroundColor: theme.colorScheme.onError,
          )
        : null;

    if (effectiveIcon != null) {
      return FilledButton.icon(
        onPressed: effectiveOnPressed,
        style: style,
        icon: effectiveIcon,
        label: Text(label),
      );
    }
    return FilledButton(
      onPressed: effectiveOnPressed,
      style: style,
      child: Text(label),
    );
  }
}

/// Dialog shell that adapts to the window.
///
/// On phones it fills the screen — the previous fixed `SizedBox(width: 520)`
/// bodies were wider than a 360dp device and left no room once the keyboard
/// opened. On wider windows it is a centred, width-capped card.
class AppFormDialog extends StatelessWidget {
  const AppFormDialog({
    super.key,
    required this.title,
    required this.child,
    this.subtitle,
    this.icon,
    this.actions = const [],
    this.maxWidth = 520,
    this.maxHeight = 640,
    this.scrollable = true,
    this.bodyPadding = const EdgeInsets.fromLTRB(
      AppSpacing.xl,
      AppSpacing.lg,
      AppSpacing.xl,
      AppSpacing.lg,
    ),
  });

  final String title;
  final String? subtitle;
  final IconData? icon;
  final Widget child;
  final List<Widget> actions;
  final double maxWidth;
  final double maxHeight;

  /// Wraps [child] in a scroll view. Turn off when the body scrolls itself
  /// (a `ListView`, a markdown preview pane, …).
  final bool scrollable;
  final EdgeInsetsGeometry bodyPadding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fullScreen = AppBreakpoints.isCompactWindow(context);

    final body = scrollable
        ? SingleChildScrollView(padding: bodyPadding, child: child)
        : Padding(padding: bodyPadding, child: child);

    return Dialog(
      insetPadding: fullScreen
          ? EdgeInsets.zero
          : const EdgeInsets.symmetric(horizontal: 40, vertical: AppSpacing.xl),
      shape: fullScreen
          ? const RoundedRectangleBorder()
          : RoundedRectangleBorder(borderRadius: AppRadius.lgAll),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: fullScreen ? double.infinity : maxWidth,
          maxHeight: fullScreen ? double.infinity : maxHeight,
        ),
        child: SafeArea(
          // Dialog routes sit beside `home` in the Navigator, so the app-level
          // SelectionArea does not reach them.
          child: SelectionArea(
            child: Column(
              mainAxisSize: fullScreen ? MainAxisSize.max : MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.xl,
                    AppSpacing.md,
                    AppSpacing.sm,
                    AppSpacing.md,
                  ),
                  child: Row(
                    children: [
                      if (icon != null) ...[
                        Icon(icon),
                        const SizedBox(width: AppSpacing.md),
                      ],
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(title, style: theme.textTheme.titleMedium),
                            if (subtitle?.isNotEmpty == true)
                              Text(
                                subtitle!,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.mutedForeground,
                                ),
                              ),
                          ],
                        ),
                      ),
                      AppIconButton(
                        icon: Icons.close_rounded,
                        tooltip: 'Close',
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Flexible(child: body),
                if (actions.isNotEmpty) ...[
                  const Divider(height: 1),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      AppSpacing.md,
                      AppSpacing.lg,
                      AppSpacing.md,
                    ),
                    child: OverflowBar(
                      alignment: MainAxisAlignment.end,
                      spacing: AppSpacing.sm,
                      overflowSpacing: AppSpacing.sm,
                      children: actions,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// Shows a SnackBar with a plain text message.
void showSnackBar(BuildContext context, String message) {
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}

const _monthNames = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

// Returns a human-readable relative time string for [date], supporting both
// past ("3h ago") and future ("in 5m") values. Returns null for null input.
String? appRelativeTime(DateTime? date) {
  if (date == null) return null;
  final now = DateTime.now();
  final diffMs = date.difference(now).inMilliseconds;
  final isFuture = diffMs > 0;
  final seconds = (diffMs.abs() / 1000).floor();
  if (seconds < 5) return 'just now';
  if (seconds < 60) return isFuture ? 'in ${seconds}s' : '${seconds}s ago';
  final minutes = (seconds / 60).floor();
  if (minutes < 60) return isFuture ? 'in ${minutes}m' : '${minutes}m ago';
  final hours = (minutes / 60).floor();
  if (hours < 24) return isFuture ? 'in ${hours}h' : '${hours}h ago';
  final days = (hours / 24).floor();
  if (isFuture) return 'in ${days}d';
  if (days == 1) return 'yesterday';
  if (days < 7) return '${days}d ago';
  final local = date.toLocal();
  return '${_monthNames[local.month - 1]} ${local.day}';
}

/// "Jan 5, 2026" in local time. [placeholder] is returned for null input.
String appFormatDate(DateTime? date, {String placeholder = '—'}) {
  if (date == null) return placeholder;
  final local = date.toLocal();
  return '${_monthNames[local.month - 1]} ${local.day}, ${local.year}';
}

/// "Jan 5, 2026 14:30" in local time. Replaces the raw `DateTime.toString()`
/// output ("2026-01-05 14:30:00.000") that used to leak into the UI.
String appFormatDateTime(DateTime? date, {String placeholder = '—'}) {
  if (date == null) return placeholder;
  final local = date.toLocal();
  final hour = local.hour.toString().padLeft(2, '0');
  final minute = local.minute.toString().padLeft(2, '0');
  return '${appFormatDate(local)} $hour:$minute';
}

/// Formats an ISO-8601 string, falling back to the raw value if unparseable.
String appFormatIsoDate(String? iso, {String placeholder = '—'}) {
  if (iso == null || iso.isEmpty) return placeholder;
  final parsed = DateTime.tryParse(iso);
  return parsed == null ? iso : appFormatDate(parsed);
}

Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  String? message,
  String confirmLabel = 'Delete',
  bool destructive = true,
  IconData? confirmIcon,
}) async {
  return await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: message != null ? Text(message) : null,
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            AppButton(
              label: confirmLabel,
              icon: confirmIcon,
              onPressed: () => Navigator.of(context).pop(true),
              destructive: destructive,
            ),
          ],
        ),
      ) ??
      false;
}

Color appToneColor(ThemeData theme, AppTone tone) {
  return switch (tone) {
    AppTone.primary => theme.colorScheme.primary,
    AppTone.success =>
      theme.brightness == Brightness.dark
          ? const Color(0xFF86EFAC)
          : const Color(0xFF15803D),
    AppTone.warning =>
      theme.brightness == Brightness.dark
          ? const Color(0xFFFCD34D)
          : const Color(0xFFB45309),
    AppTone.danger => theme.colorScheme.error,
    AppTone.neutral => theme.mutedForeground,
  };
}

Color appToneFill(ThemeData theme, AppTone tone) {
  final color = appToneColor(theme, tone);
  final amount = theme.brightness == Brightness.dark ? 0.18 : 0.09;
  return Color.lerp(theme.colorScheme.surface, color, amount)!;
}

Color appToneBorderColor(ThemeData theme, AppTone tone) {
  return appToneColor(
    theme,
    tone,
  ).withValues(alpha: theme.brightness == Brightness.dark ? 0.34 : 0.22);
}
