import 'dart:async';

import 'package:flutter/material.dart';

import '../../models/promptd_models.dart';
import '../../state/promptd_app_state.dart';
import '../chat/trace_details_dialog.dart';
import '../common/app_markdown.dart';
import '../common/app_ui.dart';

class ScheduleDetailPanel extends StatefulWidget {
  const ScheduleDetailPanel({
    super.key,
    required this.state,
    required this.schedule,
    required this.canWrite,
    required this.onTrigger,
    required this.onEdit,
    required this.onDelete,
    required this.onRefresh,
    this.onBack,
  });

  final PromptdAppState state;
  final Schedule? schedule;
  final bool canWrite;
  final FutureOr<void> Function()? onTrigger;
  final VoidCallback? onEdit;
  final Future<void> Function()? onDelete;
  final Future<void> Function() onRefresh;
  final VoidCallback? onBack;

  @override
  State<ScheduleDetailPanel> createState() => _ScheduleDetailPanelState();
}

class _ScheduleDetailPanelState extends State<ScheduleDetailPanel> {
  late Future<List<ScheduleExecution>>? _executionsFuture;

  @override
  void initState() {
    super.initState();
    _executionsFuture = _loadExecutions();
  }

  @override
  void didUpdateWidget(covariant ScheduleDetailPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.schedule?.id != widget.schedule?.id) {
      _executionsFuture = _loadExecutions();
    }
  }

  Future<List<ScheduleExecution>>? _loadExecutions() {
    final id = widget.schedule?.id;
    if (id == null || id.isEmpty) return null;
    return widget.state.scheduleExecutions(id);
  }

  @override
  Widget build(BuildContext context) {
    final current = widget.schedule;
    if (current == null) {
      return const Card(
        child: AppEmptyState(
          title: 'Select a schedule',
          message: 'Pick a schedule from the list to inspect it.',
          icon: Icons.event_repeat_rounded,
        ),
      );
    }

    return AppPanel(
      header: _ScheduleHeader(
        schedule: current,
        canWrite: widget.canWrite,
        onBack: widget.onBack,
        onTrigger: _triggerNow,
        onEdit: widget.onEdit,
        onDelete: () => _confirmDelete(context),
        onRefresh: _refreshAfterMutation,
      ),
      body: RefreshIndicator(
        onRefresh: _refreshAfterMutation,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(AppSpacing.lg),
          children: [
            _ScheduleSummary(schedule: current),
            const SizedBox(height: 14),
            _PromptWell(prompt: current.prompt),
            const SizedBox(height: 18),
            _ExecutionHistory(
              future: _executionsFuture,
              onRefresh: () => setState(() {
                _executionsFuture = _loadExecutions();
              }),
              onDelete: (execution) async {
                final confirmed = await showConfirmDialog(
                  context,
                  title: 'Delete execution?',
                  message:
                      'Delete execution from '
                      '${appFormatDateTime(execution.triggeredAt)}?',
                );
                if (!confirmed || !mounted) return;
                await widget.state.deleteScheduleExecution(
                  scheduleId: current.id,
                  executionId: execution.id,
                );
                await _refreshAfterMutation();
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Delete schedule?',
      message: 'Delete "${widget.schedule?.name ?? 'schedule'}"?',
    );
    if (confirmed) await widget.onDelete?.call();
  }

  Future<void> _triggerNow() async {
    await widget.onTrigger?.call();
    if (!mounted) return;
    setState(() => _executionsFuture = _loadExecutions());
    unawaited(
      Future<void>.delayed(const Duration(seconds: 2)).then((_) {
        if (!mounted) return;
        setState(() => _executionsFuture = _loadExecutions());
      }),
    );
  }

  Future<void> _refreshAfterMutation() async {
    await widget.onRefresh();
    if (!mounted) return;
    setState(() => _executionsFuture = _loadExecutions());
  }
}

class _ScheduleHeader extends StatelessWidget {
  const _ScheduleHeader({
    required this.schedule,
    required this.canWrite,
    required this.onBack,
    required this.onTrigger,
    required this.onEdit,
    required this.onDelete,
    required this.onRefresh,
  });

  final Schedule schedule;
  final bool canWrite;
  final VoidCallback? onBack;
  final Future<void> Function()? onTrigger;
  final VoidCallback? onEdit;
  final VoidCallback onDelete;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tone = schedule.enabled ? AppTone.primary : AppTone.warning;
    final statusColor = appToneColor(theme, tone);

    return LayoutBuilder(
      builder: (context, constraints) {
        // Four 48dp targets plus a back button do not fit next to a title on a
        // phone, so edit/delete move into an overflow menu.
        final compact =
            AppBreakpoints.classify(constraints.maxWidth) ==
            AppWidthClass.compact;

        return AppPanelHeader(
          title: schedule.name,
          subtitle: schedule.enabled ? 'Enabled' : 'Disabled',
          leading: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (onBack != null)
                AppIconButton(
                  icon: Icons.arrow_back_rounded,
                  tooltip: 'Back to schedules',
                  onPressed: onBack,
                ),
              Icon(
                schedule.enabled
                    ? Icons.event_available_outlined
                    : Icons.event_busy_outlined,
                color: statusColor,
              ),
              const SizedBox(width: AppSpacing.xs),
            ],
          ),
          actions: [
            AppIconButton(
              icon: Icons.play_arrow_rounded,
              tooltip: 'Run now',
              variant: AppIconButtonVariant.tonal,
              onPressed: canWrite && onTrigger != null
                  ? () => unawaited(onTrigger!())
                  : null,
            ),
            if (compact)
              PopupMenuButton<String>(
                tooltip: 'Schedule actions',
                style: const ButtonStyle(
                  mouseCursor: WidgetStatePropertyAll(
                    WidgetStateMouseCursor.clickable,
                  ),
                ),
                onSelected: (value) {
                  switch (value) {
                    case 'refresh':
                      unawaited(onRefresh());
                    case 'edit':
                      onEdit?.call();
                    case 'delete':
                      onDelete();
                  }
                },
                itemBuilder: (context) => [
                  const PopupMenuItem(
                    value: 'refresh',
                    mouseCursor: WidgetStateMouseCursor.clickable,
                    child: Row(
                      children: [
                        Icon(Icons.refresh_rounded),
                        SizedBox(width: 10),
                        Text('Refresh'),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'edit',
                    enabled: canWrite,
                    mouseCursor: WidgetStateMouseCursor.clickable,
                    child: const Row(
                      children: [
                        Icon(Icons.edit_outlined),
                        SizedBox(width: 10),
                        Text('Edit'),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'delete',
                    enabled: canWrite,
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
              )
            else ...[
              AppIconButton(
                icon: Icons.refresh_rounded,
                tooltip: 'Refresh',
                onPressed: () => unawaited(onRefresh()),
              ),
              AppIconButton(
                icon: Icons.edit_outlined,
                tooltip: 'Edit',
                onPressed: canWrite ? onEdit : null,
              ),
              AppIconButton(
                icon: Icons.delete_outline_rounded,
                tooltip: 'Delete',
                color: theme.colorScheme.error,
                onPressed: canWrite ? onDelete : null,
              ),
            ],
          ],
        );
      },
    );
  }
}

class _ScheduleSummary extends StatelessWidget {
  const _ScheduleSummary({required this.schedule});

  final Schedule schedule;

  @override
  Widget build(BuildContext context) {
    final params = schedule.params;
    return Wrap(
      spacing: AppSpacing.sm,
      runSpacing: AppSpacing.sm,
      children: [
        AppInfoChip(icon: Icons.repeat_rounded, label: schedule.type),
        AppInfoChip(
          icon: Icons.schedule_rounded,
          label: schedule.type == 'once'
              ? appFormatDateTime(schedule.runAt)
              : schedule.cronExpr ?? '—',
        ),
        AppInfoChip(
          icon: Icons.cloud_queue_rounded,
          label: schedule.provider ?? 'Auto',
        ),
        AppInfoChip(
          icon: Icons.memory_rounded,
          label: schedule.modelId ?? 'Auto',
        ),
        if (schedule.systemPrompt?.isNotEmpty == true)
          AppInfoChip(
            icon: Icons.psychology_outlined,
            label: schedule.systemPrompt!,
          ),
        AppInfoChip(
          icon: Icons.build_outlined,
          label: schedule.allowedTools?.isNotEmpty == true
              ? '${schedule.allowedTools!.length} tools'
              : 'All tools',
        ),
        AppInfoChip(
          icon: Icons.timeline_rounded,
          label: schedule.traceEnabled == null
              ? 'Trace default'
              : schedule.traceEnabled!
              ? 'Trace on'
              : 'Trace off',
        ),
        AppInfoChip(
          icon: Icons.history_rounded,
          label: schedule.retainHistory == 0
              ? 'Keep all'
              : 'Keep ${schedule.retainHistory}',
        ),
        if (params != null && !params.isEmpty)
          AppInfoChip(icon: Icons.tune_rounded, label: _params(params)),
      ],
    );
  }

  String _params(LlmParams params) {
    return [
      if (params.temperature != null) 'temp=${params.temperature}',
      if (params.maxTokens != null) 'max=${params.maxTokens}',
      if (params.topP != null) 'top_p=${params.topP}',
      if (params.topK != null) 'top_k=${params.topK}',
    ].join(' · ');
  }
}

class _PromptWell extends StatelessWidget {
  const _PromptWell({required this.prompt});

  final String prompt;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Prompt', style: theme.textTheme.labelLarge),
        const SizedBox(height: 6),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: theme.colorScheme.outlineVariant),
          ),
          child: AppSelectableText(
            prompt,
            style: theme.textTheme.bodyMedium?.copyWith(height: 1.5),
          ),
        ),
      ],
    );
  }
}

class _ExecutionHistory extends StatelessWidget {
  const _ExecutionHistory({
    required this.future,
    required this.onRefresh,
    required this.onDelete,
  });

  final Future<List<ScheduleExecution>>? future;
  final VoidCallback onRefresh;
  final Future<void> Function(ScheduleExecution execution) onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text('Previous executions', style: theme.textTheme.titleMedium),
            const Spacer(),
            AppIconButton(
              icon: Icons.refresh_rounded,
              tooltip: 'Refresh executions',
              onPressed: onRefresh,
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (future == null)
          const Text('No schedule selected')
        else
          FutureBuilder<List<ScheduleExecution>>(
            future: future,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                );
              }
              final executions = snapshot.data ?? const [];
              if (executions.isEmpty) {
                return AppEmptyState(
                  title: 'No executions yet',
                  message: 'Run this schedule to build execution history.',
                  icon: Icons.history_rounded,
                  action: AppIconButton(
                    icon: Icons.refresh_rounded,
                    tooltip: 'Refresh executions',
                    variant: AppIconButtonVariant.tonal,
                    onPressed: onRefresh,
                  ),
                );
              }
              return Column(
                children: [
                  for (final execution in executions)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _ExecutionCard(
                        execution: execution,
                        onDelete: () => onDelete(execution),
                      ),
                    ),
                ],
              );
            },
          ),
      ],
    );
  }
}

class _ExecutionCard extends StatefulWidget {
  const _ExecutionCard({required this.execution, required this.onDelete});

  final ScheduleExecution execution;
  final Future<void> Function() onDelete;

  @override
  State<_ExecutionCard> createState() => _ExecutionCardState();
}

class _ExecutionCardState extends State<_ExecutionCard> {
  bool _responseExpanded = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final statusTone = switch (widget.execution.status) {
      'success' => AppTone.success,
      'error' => AppTone.danger,
      _ => AppTone.primary,
    };
    final statusColor = appToneColor(theme, statusTone);
    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: statusColor.withValues(alpha: 0.42)),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            LayoutBuilder(
              builder: (context, constraints) {
                final compact = constraints.maxWidth < 320;
                final statusLine = Row(
                  mainAxisSize: compact ? MainAxisSize.max : MainAxisSize.min,
                  children: [
                    Icon(Icons.circle, size: 9, color: statusColor),
                    const SizedBox(width: 7),
                    AppPill(label: widget.execution.status, tone: statusTone),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Tooltip(
                        message: appFormatDateTime(
                          widget.execution.triggeredAt,
                        ),
                        child: Text(
                          appRelativeTime(widget.execution.triggeredAt) ?? '',
                          style: theme.textTheme.bodySmall,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                );
                final actions = Wrap(
                  spacing: 4,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (widget.execution.trace.isNotEmpty)
                      TextButton.icon(
                        onPressed: () => showTraceDetailsDialog(
                          context,
                          widget.execution.trace,
                        ),
                        icon: const Icon(Icons.bolt_rounded, size: 16),
                        label: const Text('LLM Trace'),
                        style: const ButtonStyle(
                          visualDensity: VisualDensity.compact,
                          mouseCursor: WidgetStatePropertyAll(
                            SystemMouseCursors.click,
                          ),
                        ),
                      ),
                    AppIconButton(
                      icon: Icons.delete_outline_rounded,
                      tooltip: 'Delete execution',
                      color: theme.colorScheme.error,
                      onPressed: widget.onDelete,
                    ),
                  ],
                );

                if (compact) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      statusLine,
                      Align(alignment: Alignment.centerRight, child: actions),
                    ],
                  );
                }
                return Row(
                  children: [
                    Expanded(child: statusLine),
                    const SizedBox(width: 6),
                    actions,
                  ],
                );
              },
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                if (widget.execution.providerUsed?.isNotEmpty == true ||
                    widget.execution.modelUsed?.isNotEmpty == true)
                  AppMetaText(
                    value: [
                      widget.execution.providerUsed,
                      widget.execution.modelUsed,
                    ].where((value) => value?.isNotEmpty == true).join(' · '),
                  ),
                if (widget.execution.durationMs != null)
                  AppMetaText(value: _duration(widget.execution.durationMs!)),
                if (widget.execution.llmCalls != null)
                  AppMetaText(value: '${widget.execution.llmCalls} LLM calls'),
                if (widget.execution.toolCalls != null)
                  AppMetaText(
                    value: '${widget.execution.toolCalls} tool calls',
                  ),
              ],
            ),
            if (widget.execution.error?.isNotEmpty == true) ...[
              const SizedBox(height: 8),
              Text(
                widget.execution.error!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.error,
                ),
              ),
            ],
            if (widget.execution.response?.isNotEmpty == true) ...[
              const SizedBox(height: 10),
              InkWell(
                onTap: () =>
                    setState(() => _responseExpanded = !_responseExpanded),
                mouseCursor: SystemMouseCursors.click,
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.surfaceContainerHighest,
                    borderRadius: BorderRadius.circular(8),
                    border: Border(
                      left: BorderSide(
                        color: theme.colorScheme.primary,
                        width: 3,
                      ),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            _responseExpanded
                                ? Icons.keyboard_arrow_down_rounded
                                : Icons.keyboard_arrow_right_rounded,
                            size: 18,
                            color: theme.colorScheme.onSurface.withValues(
                              alpha: 0.62,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'Response',
                            style: theme.textTheme.labelMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                      if (_responseExpanded) ...[
                        const SizedBox(height: 10),
                        AppMarkdown(
                          data: widget.execution.response!,
                          baseStyle: theme.textTheme.bodySmall,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  String _duration(int ms) =>
      ms < 1000 ? '${ms}ms' : '${(ms / 1000).toStringAsFixed(1)}s';
}
