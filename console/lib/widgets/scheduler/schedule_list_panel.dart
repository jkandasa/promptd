import 'package:flutter/material.dart';

import '../../models/promptd_models.dart';
import '../../state/promptd_app_state.dart';
import '../common/app_ui.dart';

class ScheduleListPanel extends StatefulWidget {
  const ScheduleListPanel({
    super.key,
    required this.state,
    required this.selectedId,
    required this.onSelected,
    required this.onOpen,
    required this.onCreate,
    this.onRefresh,
  });

  final PromptdAppState state;
  final String? selectedId;
  final ValueChanged<Schedule> onSelected;
  final ValueChanged<Schedule> onOpen;
  final VoidCallback onCreate;
  final Future<void> Function()? onRefresh;

  @override
  State<ScheduleListPanel> createState() => _ScheduleListPanelState();
}

class _ScheduleListPanelState extends State<ScheduleListPanel> {
  final _searchController = TextEditingController();
  String _statusFilter = 'all';
  String _sortKey = 'default';
  bool _refreshing = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.state.me?.permissions.schedulesRead != true) {
      return const Card(
        child: AppEmptyState(
          title: 'Schedules unavailable',
          message: 'Schedule access is not enabled for this user.',
          icon: Icons.lock_outline_rounded,
        ),
      );
    }

    final all = widget.state.schedules;
    final schedules = _filteredSchedules();
    final canWrite = widget.state.me?.permissions.schedulesWrite ?? false;

    return AppPanel(
      header: AppPanelHeader(
        title: 'Schedules',
        subtitle: schedules.length == all.length
            ? '${all.length} schedule${all.length == 1 ? '' : 's'}'
            : '${schedules.length} of ${all.length} schedules',
        actions: [
          if (widget.onRefresh != null)
            AppRefreshButton(
              loading: _refreshing,
              onRefresh: _refresh,
              tooltip: 'Refresh schedules',
              filled: false,
            ),
          if (canWrite)
            AppIconButton(
              icon: Icons.add_rounded,
              tooltip: 'New schedule',
              variant: AppIconButtonVariant.tonal,
              onPressed: widget.onCreate,
            ),
        ],
      ),
      toolbar: _ScheduleToolbar(
        controller: _searchController,
        statusFilter: _statusFilter,
        sortKey: _sortKey,
        totalCount: all.length,
        enabledCount: all.where((s) => s.enabled).length,
        disabledCount: all.where((s) => !s.enabled).length,
        onSearchChanged: () => setState(() {}),
        onStatusChanged: (value) => setState(() => _statusFilter = value),
        onSortChanged: (value) => setState(() => _sortKey = value),
      ),
      body: RefreshIndicator(
        onRefresh: () async => widget.onRefresh?.call(),
        child: all.isEmpty
            ? _EmptySchedules(onCreate: canWrite ? widget.onCreate : null)
            : schedules.isEmpty
            ? _NoFilterMatches(onClear: _clearFilters)
            : LayoutBuilder(
                builder: (context, constraints) {
                  final compact =
                      AppBreakpoints.classify(constraints.maxWidth) ==
                      AppWidthClass.compact;
                  return ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(
                      compact ? AppSpacing.md : AppSpacing.lg,
                      0,
                      compact ? AppSpacing.md : AppSpacing.lg,
                      AppSpacing.md,
                    ),
                    itemCount: schedules.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(height: AppSpacing.sm),
                    itemBuilder: (context, index) {
                      final schedule = schedules[index];
                      return _ScheduleTile(
                        schedule: schedule,
                        compact: compact,
                        selected: schedule.id == widget.selectedId,
                        onTap: () => widget.onSelected(schedule),
                        // A double tap is not a discoverable touch gesture;
                        // on compact layouts a single tap already opens.
                        onDoubleTap: compact
                            ? null
                            : () => widget.onOpen(schedule),
                      );
                    },
                  );
                },
              ),
      ),
    );
  }

  Future<void> _refresh() async {
    setState(() => _refreshing = true);
    try {
      await widget.onRefresh?.call();
    } finally {
      if (mounted) setState(() => _refreshing = false);
    }
  }

  List<Schedule> _filteredSchedules() {
    final query = _searchController.text.trim().toLowerCase();
    final filtered = widget.state.schedules.where((schedule) {
      if (query.isNotEmpty &&
          !schedule.name.toLowerCase().contains(query) &&
          !schedule.prompt.toLowerCase().contains(query)) {
        return false;
      }
      if (_statusFilter == 'enabled' && !schedule.enabled) return false;
      if (_statusFilter == 'disabled' && schedule.enabled) return false;
      return true;
    }).toList();

    if (_sortKey == 'name') {
      filtered.sort((a, b) => a.name.compareTo(b.name));
    } else if (_sortKey == 'lastRun') {
      filtered.sort(
        (a, b) => (b.lastRunAt ?? DateTime.fromMillisecondsSinceEpoch(0))
            .compareTo(a.lastRunAt ?? DateTime.fromMillisecondsSinceEpoch(0)),
      );
    } else if (_sortKey == 'nextRun') {
      filtered.sort(
        (a, b) => (a.nextRunAt ?? DateTime.fromMillisecondsSinceEpoch(0))
            .compareTo(b.nextRunAt ?? DateTime.fromMillisecondsSinceEpoch(0)),
      );
    }
    return filtered;
  }

  void _clearFilters() {
    setState(() {
      _searchController.clear();
      _statusFilter = 'all';
      _sortKey = 'default';
    });
  }
}

class _ScheduleToolbar extends StatelessWidget {
  const _ScheduleToolbar({
    required this.controller,
    required this.statusFilter,
    required this.sortKey,
    required this.totalCount,
    required this.enabledCount,
    required this.disabledCount,
    required this.onSearchChanged,
    required this.onStatusChanged,
    required this.onSortChanged,
  });

  final TextEditingController controller;
  final String statusFilter;
  final String sortKey;
  final int totalCount;
  final int enabledCount;
  final int disabledCount;
  final VoidCallback onSearchChanged;
  final ValueChanged<String> onStatusChanged;
  final ValueChanged<String> onSortChanged;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact =
            AppBreakpoints.classify(constraints.maxWidth) ==
            AppWidthClass.compact;
        final search = AppSearchField(
          controller: controller,
          hint: 'Search schedules…',
          dense: true,
          onChanged: onSearchChanged,
        );
        final filters = Wrap(
          spacing: AppSpacing.md,
          runSpacing: AppSpacing.sm,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            AppSegmentedFilter<String>(
              selected: statusFilter,
              onSelected: onStatusChanged,
              chipThreshold: 380,
              options: [
                AppFilterOption(value: 'all', label: 'All', count: totalCount),
                AppFilterOption(
                  value: 'enabled',
                  label: 'Active',
                  count: enabledCount,
                ),
                AppFilterOption(
                  value: 'disabled',
                  label: 'Disabled',
                  count: disabledCount,
                ),
              ],
            ),
            PopupMenuButton<String>(
              tooltip: 'Sort schedules',
              initialValue: sortKey,
              onSelected: onSortChanged,
              itemBuilder: (context) => const [
                PopupMenuItem(value: 'default', child: Text('Default order')),
                PopupMenuItem(value: 'name', child: Text('Name')),
                PopupMenuItem(value: 'lastRun', child: Text('Last run')),
                PopupMenuItem(value: 'nextRun', child: Text('Next run')),
              ],
              child: AppInfoChip(
                icon: Icons.sort_rounded,
                label: _sortLabel(sortKey),
                trailingIcon: Icons.keyboard_arrow_down_rounded,
              ),
            ),
          ],
        );

        return Padding(
          padding: EdgeInsets.fromLTRB(
            compact ? AppSpacing.md : AppSpacing.lg,
            AppSpacing.md,
            compact ? AppSpacing.md : AppSpacing.lg,
            AppSpacing.md,
          ),
          child: compact
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    search,
                    const SizedBox(height: AppSpacing.sm),
                    filters,
                  ],
                )
              : Row(
                  children: [
                    SizedBox(width: 320, child: search),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(child: filters),
                  ],
                ),
        );
      },
    );
  }

  String _sortLabel(String value) {
    return switch (value) {
      'name' => 'Name',
      'lastRun' => 'Last run',
      'nextRun' => 'Next run',
      _ => 'Default',
    };
  }
}

class _ScheduleTile extends StatelessWidget {
  const _ScheduleTile({
    required this.schedule,
    required this.compact,
    required this.selected,
    required this.onTap,
    required this.onDoubleTap,
  });

  final Schedule schedule;
  final bool compact;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback? onDoubleTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Material(
      color: selected ? theme.selectedFill : Colors.transparent,
      borderRadius: AppRadius.smAll,
      child: InkWell(
        onTap: onTap,
        onDoubleTap: onDoubleTap,
        mouseCursor: SystemMouseCursors.click,
        borderRadius: AppRadius.smAll,
        child: Container(
          padding: EdgeInsets.all(compact ? AppSpacing.md : 14),
          decoration: BoxDecoration(
            borderRadius: AppRadius.smAll,
            border: Border.all(
              color: selected
                  ? theme.colorScheme.primary
                  : theme.colorScheme.outlineVariant,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (!compact) ...[
                    Icon(
                      schedule.enabled
                          ? Icons.event_available_outlined
                          : Icons.event_busy_outlined,
                      color: schedule.enabled
                          ? theme.colorScheme.primary
                          : theme.subtleForeground,
                    ),
                    const SizedBox(width: AppSpacing.md),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 7,
                          runSpacing: AppSpacing.xs,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              schedule.name,
                              style: theme.textTheme.titleSmall,
                            ),
                            AppPill(
                              label: schedule.enabled ? 'enabled' : 'disabled',
                              tone: schedule.enabled
                                  ? AppTone.success
                                  : AppTone.warning,
                            ),
                            AppPill(
                              label: schedule.type,
                              tone: schedule.type == 'cron'
                                  ? AppTone.primary
                                  : AppTone.warning,
                            ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        Text(
                          schedule.prompt,
                          maxLines: compact ? 2 : 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.mutedForeground,
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: theme.subtleForeground,
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              Wrap(
                spacing: compact ? 10 : AppSpacing.md,
                runSpacing: 5,
                children: [
                  AppMetaText(
                    label: 'Schedule',
                    value: _scheduleLine(schedule),
                  ),
                  AppMetaText(
                    label: 'Last',
                    value: appRelativeTime(schedule.lastRunAt) ?? '—',
                  ),
                  AppMetaText(
                    label: 'Next',
                    value: schedule.enabled
                        ? appRelativeTime(schedule.nextRunAt) ?? '—'
                        : '—',
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _scheduleLine(Schedule schedule) {
    if (schedule.type == 'once') {
      return schedule.runAt == null
          ? 'Once'
          : 'Once · ${appFormatDateTime(schedule.runAt)}';
    }
    return schedule.cronExpr ?? 'cron';
  }
}

class _EmptySchedules extends StatelessWidget {
  const _EmptySchedules({required this.onCreate});

  final VoidCallback? onCreate;

  @override
  Widget build(BuildContext context) {
    return AppEmptyState(
      title: 'No schedules configured',
      message: 'Create a scheduled prompt to run it automatically.',
      icon: Icons.event_repeat_rounded,
      action: onCreate == null
          ? null
          : AppButton(
              label: 'Create first schedule',
              icon: Icons.add_rounded,
              onPressed: onCreate,
            ),
    );
  }
}

class _NoFilterMatches extends StatelessWidget {
  const _NoFilterMatches({required this.onClear});

  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return AppEmptyState(
      title: 'No schedules match the current filters',
      message: 'Try a different search, status, or sort option.',
      icon: Icons.search_off_rounded,
      action: TextButton(
        onPressed: onClear,
        child: const Text('Clear filters'),
      ),
    );
  }
}
