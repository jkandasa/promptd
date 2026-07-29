import 'package:flutter/material.dart';

import '../models/promptd_models.dart';
import 'brand_mark.dart';
import 'common/app_ui.dart';

enum ConsoleSection { chat, scheduler, tools, admin }

typedef _Destination = ({ConsoleSection section, IconData icon, String label});

class AppShell extends StatelessWidget {
  const AppShell({
    super.key,
    required this.section,
    required this.themeMode,
    required this.me,
    required this.serverUrl,
    required this.loading,
    required this.onSectionSelected,
    required this.onThemeModeChanged,
    required this.onRefresh,
    required this.onLogout,
    required this.onApiKeys,
    required this.child,
    this.error,
    this.onDismissError,
  });

  final ConsoleSection section;
  final ThemeMode themeMode;
  final AuthMe me;
  final String serverUrl;
  final bool loading;
  final ValueChanged<ConsoleSection> onSectionSelected;
  final ValueChanged<ThemeMode> onThemeModeChanged;
  final Future<void> Function() onRefresh;
  final Future<void> Function() onLogout;
  final VoidCallback onApiKeys;
  final Widget child;

  /// Surfaced for every section. Failures used to set `state.error` from ten
  /// call sites but were only rendered inside the chat workspace, so a failed
  /// admin/scheduler/tools refresh looked identical to an empty result.
  final String? error;
  final VoidCallback? onDismissError;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final widthClass = AppBreakpoints.classify(constraints.maxWidth);
        // Phones and small tablets get a bottom navigation bar; anything wider
        // gets a persistent rail, extended once there is room for labels.
        final useRail = widthClass.index >= AppWidthClass.expanded.index;
        final useExtendedRail = widthClass == AppWidthClass.large;
        final compact = widthClass == AppWidthClass.compact;
        // A phone in landscape has ~390dp of height for the top bar, the
        // disclaimer, the nav bar and a composer. Trim the chrome there.
        final shortViewport = constraints.maxHeight < 520;
        final destinations = _destinations(me);
        final gutter = AppSpacing.gutter(widthClass);

        return Scaffold(
          body: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  theme.scaffoldBackgroundColor,
                  theme.colorScheme.surfaceContainerLowest,
                ],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
            ),
            child: SafeArea(
              bottom: false,
              child: Column(
                children: [
                  _TopBar(
                    compact: compact || shortViewport,
                    loading: loading,
                    me: me,
                    serverUrl: serverUrl,
                    themeMode: themeMode,
                    onRefresh: onRefresh,
                    onThemeModeChanged: onThemeModeChanged,
                    onLogout: onLogout,
                    onApiKeys: onApiKeys,
                  ),
                  if (error != null)
                    Padding(
                      padding: EdgeInsets.fromLTRB(gutter, gutter, gutter, 0),
                      child: AppNotice(
                        message: error!,
                        tone: AppTone.danger,
                        actionLabel: 'Retry',
                        onAction: onRefresh,
                        onDismiss: onDismissError,
                      ),
                    ),
                  Expanded(
                    child: Row(
                      children: [
                        if (useRail)
                          Container(
                            width: useExtendedRail ? 252 : 92,
                            decoration: BoxDecoration(
                              border: Border(
                                right: BorderSide(
                                  color: theme.colorScheme.outlineVariant,
                                ),
                              ),
                            ),
                            child: SafeArea(
                              top: false,
                              child: _SectionRail(
                                section: section,
                                extended: useExtendedRail,
                                destinations: destinations,
                                onSectionSelected: onSectionSelected,
                              ),
                            ),
                          ),
                        Expanded(
                          child: Padding(
                            padding: EdgeInsets.all(gutter),
                            child: RepaintBoundary(child: child),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          bottomNavigationBar: _BottomChrome(
            compact: compact,
            // The AI disclaimer belongs where model output appears. On every
            // other section it was pure chrome, and in landscape there is no
            // room for it at all.
            showDisclaimer: section == ConsoleSection.chat && !shortViewport,
            showNav: !useRail,
            section: section,
            destinations: destinations,
            onSectionSelected: onSectionSelected,
          ),
        );
      },
    );
  }

  static List<_Destination> _destinations(AuthMe me) => [
    (
      section: ConsoleSection.chat,
      icon: Icons.chat_bubble_outline_rounded,
      label: 'Chat',
    ),
    (
      section: ConsoleSection.scheduler,
      icon: Icons.event_repeat_rounded,
      label: 'Scheduler',
    ),
    (
      section: ConsoleSection.tools,
      icon: Icons.build_circle_outlined,
      label: 'Tools',
    ),
    if (me.permissions.admin || me.superAdmin)
      (
        section: ConsoleSection.admin,
        icon: Icons.admin_panel_settings_outlined,
        label: 'Admin',
      ),
  ];
}

class _TopBar extends StatelessWidget {
  const _TopBar({
    required this.compact,
    required this.loading,
    required this.me,
    required this.serverUrl,
    required this.themeMode,
    required this.onRefresh,
    required this.onThemeModeChanged,
    required this.onLogout,
    required this.onApiKeys,
  });

  final bool compact;
  final bool loading;
  final AuthMe me;
  final String serverUrl;
  final ThemeMode themeMode;
  final Future<void> Function() onRefresh;
  final ValueChanged<ThemeMode> onThemeModeChanged;
  final Future<void> Function() onLogout;
  final VoidCallback onApiKeys;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      height: AppSizes.appBar(
        compact ? AppWidthClass.compact : AppWidthClass.expanded,
      ),
      padding: EdgeInsets.symmetric(
        horizontal: compact ? AppSpacing.md : AppSpacing.lg,
      ),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface.withValues(alpha: 0.9),
        border: Border(
          bottom: BorderSide(color: theme.colorScheme.outlineVariant),
        ),
      ),
      child: Row(
        children: [
          BrandMark(size: compact ? 30 : 44),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Promptd',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.titleMedium,
                ),
                // The tagline is the first thing to go on a phone: the row has
                // to fit three controls plus the avatar at 360dp.
                if (!compact)
                  Text(
                    'AI Assistant Console',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.mutedForeground,
                    ),
                  ),
              ],
            ),
          ),
          AppRefreshButton(
            loading: loading,
            onRefresh: onRefresh,
            filled: false,
          ),
          PopupMenuButton<ThemeMode>(
            tooltip: 'Theme',
            icon: Icon(_themeIcon(themeMode)),
            style: const ButtonStyle(
              mouseCursor: WidgetStatePropertyAll(
                WidgetStateMouseCursor.clickable,
              ),
            ),
            onSelected: onThemeModeChanged,
            itemBuilder: (context) => [
              _themeMenuItem(
                context,
                mode: ThemeMode.light,
                selected: themeMode == ThemeMode.light,
                icon: Icons.light_mode_outlined,
                label: 'Light',
              ),
              _themeMenuItem(
                context,
                mode: ThemeMode.dark,
                selected: themeMode == ThemeMode.dark,
                icon: Icons.dark_mode_outlined,
                label: 'Dark',
              ),
              _themeMenuItem(
                context,
                mode: ThemeMode.system,
                selected: themeMode == ThemeMode.system,
                icon: Icons.brightness_auto_outlined,
                label: 'System',
              ),
            ],
          ),
          const SizedBox(width: AppSpacing.xs),
          PopupMenuButton<String>(
            tooltip: me.userId,
            style: const ButtonStyle(
              mouseCursor: WidgetStatePropertyAll(
                WidgetStateMouseCursor.clickable,
              ),
            ),
            onSelected: (value) {
              if (value == 'logout') onLogout();
              if (value == 'api_keys') onApiKeys();
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                enabled: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(me.userId, style: theme.textTheme.labelLarge),
                    Text(
                      serverUrl,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const PopupMenuDivider(),
              const PopupMenuItem(
                value: 'api_keys',
                mouseCursor: WidgetStateMouseCursor.clickable,
                child: Row(
                  children: [
                    Icon(Icons.key_rounded),
                    SizedBox(width: 10),
                    Text('API Keys'),
                  ],
                ),
              ),
              const PopupMenuDivider(),
              const PopupMenuItem(
                value: 'logout',
                mouseCursor: WidgetStateMouseCursor.clickable,
                child: Row(
                  children: [
                    Icon(Icons.logout_rounded),
                    SizedBox(width: 10),
                    Text('Sign out'),
                  ],
                ),
              ),
            ],
            child: CircleAvatar(
              radius: compact ? 16 : 19,
              backgroundColor: theme.colorScheme.primary.withValues(
                alpha: 0.14,
              ),
              child: Text(
                _initials(me.userId),
                style: theme.textTheme.labelLarge?.copyWith(
                  color: theme.colorScheme.primary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  IconData _themeIcon(ThemeMode mode) {
    return switch (mode) {
      ThemeMode.light => Icons.light_mode_outlined,
      ThemeMode.dark => Icons.dark_mode_outlined,
      ThemeMode.system => Icons.brightness_auto_outlined,
    };
  }

  PopupMenuItem<ThemeMode> _themeMenuItem(
    BuildContext context, {
    required ThemeMode mode,
    required bool selected,
    required IconData icon,
    required String label,
  }) {
    return PopupMenuItem(
      value: mode,
      mouseCursor: WidgetStateMouseCursor.clickable,
      child: Row(
        children: [
          Icon(icon),
          const SizedBox(width: 10),
          Expanded(child: Text(label)),
          if (selected)
            Icon(
              Icons.check_rounded,
              color: Theme.of(context).colorScheme.primary,
            ),
        ],
      ),
    );
  }

  String _initials(String value) {
    final trimmed = value.trim();
    if (trimmed.isEmpty) return '?';
    return trimmed.characters.first.toUpperCase();
  }
}

/// Disclaimer strip plus, on non-rail layouts, the bottom navigation bar.
class _BottomChrome extends StatelessWidget {
  const _BottomChrome({
    required this.compact,
    required this.showNav,
    required this.showDisclaimer,
    required this.section,
    required this.destinations,
    required this.onSectionSelected,
  });

  final bool compact;
  final bool showNav;
  final bool showDisclaimer;
  final ConsoleSection section;
  final List<_Destination> destinations;
  final ValueChanged<ConsoleSection> onSectionSelected;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final selectedIndex = destinations.indexWhere(
      (item) => item.section == section,
    );

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showDisclaimer)
          Container(
            width: double.infinity,
            padding: EdgeInsets.symmetric(
              horizontal: AppSpacing.lg,
              vertical: compact ? AppSpacing.xs : AppSpacing.sm,
            ),
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              border: Border(
                top: BorderSide(color: theme.colorScheme.outlineVariant),
              ),
            ),
            child: Text(
              'AI can make mistakes. Verify important information.',
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style:
                  (compact
                          ? theme.textTheme.labelSmall
                          : theme.textTheme.bodySmall)
                      ?.copyWith(color: theme.mutedForeground),
            ),
          ),
        if (showNav)
          NavigationBar(
            selectedIndex: selectedIndex < 0 ? 0 : selectedIndex,
            height: 64,
            labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
            onDestinationSelected: (index) =>
                onSectionSelected(destinations[index].section),
            destinations: [
              for (final item in destinations)
                NavigationDestination(icon: Icon(item.icon), label: item.label),
            ],
          ),
      ],
    );
  }
}

class _SectionRail extends StatelessWidget {
  const _SectionRail({
    required this.section,
    required this.extended,
    required this.destinations,
    required this.onSectionSelected,
  });

  final ConsoleSection section;
  final bool extended;
  final List<_Destination> destinations;
  final ValueChanged<ConsoleSection> onSectionSelected;

  @override
  Widget build(BuildContext context) {
    if (!extended) {
      return NavigationRail(
        selectedIndex: destinations.indexWhere(
          (item) => item.section == section,
        ),
        onDestinationSelected: (index) {
          onSectionSelected(destinations[index].section);
        },
        labelType: NavigationRailLabelType.all,
        destinations: [
          for (final item in destinations)
            NavigationRailDestination(
              icon: Icon(item.icon),
              selectedIcon: Icon(item.icon),
              label: Text(item.label),
            ),
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(14, 18, 14, 18),
      children: [
        for (final item in destinations)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.sm),
            child: _SectionButton(
              icon: item.icon,
              label: item.label,
              selected: item.section == section,
              onTap: () => onSectionSelected(item.section),
            ),
          ),
      ],
    );
  }
}

class _SectionButton extends StatelessWidget {
  const _SectionButton({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final foreground = selected
        ? theme.selectedForeground
        : theme.mutedForeground;

    return Material(
      color: selected ? theme.selectedFill : Colors.transparent,
      borderRadius: AppRadius.smAll,
      child: InkWell(
        onTap: onTap,
        mouseCursor: SystemMouseCursors.click,
        borderRadius: AppRadius.smAll,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          child: Row(
            children: [
              Icon(icon, color: foreground),
              const SizedBox(width: AppSpacing.md),
              Text(
                label,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: foreground,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
