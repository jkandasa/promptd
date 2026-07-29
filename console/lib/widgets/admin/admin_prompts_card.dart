import 'package:flutter/material.dart';

import '../../models/promptd_models.dart';
import '../../state/promptd_app_state.dart';
import '../common/app_markdown.dart';
import '../common/app_ui.dart';
import 'admin_card.dart';

class AdminPromptsCard extends StatefulWidget {
  const AdminPromptsCard({super.key, required this.state, this.expand = false});

  final PromptdAppState state;
  final bool expand;

  @override
  State<AdminPromptsCard> createState() => _AdminPromptsCardState();
}

class _AdminPromptsCardState extends State<AdminPromptsCard> {
  final _filterCtrl = TextEditingController();
  String _filter = '';

  @override
  void dispose() {
    _filterCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final all = widget.state.managedSystemPrompts;
    final prompts = _filter.isEmpty
        ? all
        : all.where((p) => p.name.toLowerCase().contains(_filter)).toList();

    return AdminCard(
      title: 'System Prompts',
      icon: Icons.article_outlined,
      expand: widget.expand,
      action: AppIconButton(
        icon: Icons.add_rounded,
        tooltip: 'Create system prompt',
        variant: AppIconButtonVariant.tonal,
        onPressed: () => _showPromptDialog(context),
      ),
      filter: AdminFilterField(
        controller: _filterCtrl,
        hint: 'Filter prompts…',
        onChanged: (v) => setState(() => _filter = v.trim().toLowerCase()),
      ),
      emptyMessage: all.isEmpty
          ? 'No system prompts'
          : 'No matches for "$_filter"',
      children: [
        for (final prompt in prompts)
          AdminListRow(
            title: prompt.name,
            subtitle: prompt.content,
            actions: [
              AppIconButton(
                icon: Icons.edit_outlined,
                tooltip: 'Edit',
                onPressed: () => _showPromptDialog(context, prompt: prompt),
              ),
              AppIconButton(
                icon: Icons.delete_outline_rounded,
                tooltip: 'Delete',
                onPressed: () => _deletePrompt(context, prompt.name),
              ),
            ],
          ),
      ],
    );
  }

  Future<void> _deletePrompt(BuildContext context, String name) async {
    final ok = await showConfirmDialog(
      context,
      title: 'Delete prompt?',
      message: 'Delete "$name"?',
    );
    if (ok) await widget.state.deleteSystemPrompt(name);
  }

  Future<void> _showPromptDialog(
    BuildContext context, {
    ManagedSystemPrompt? prompt,
  }) async {
    final isCreate = prompt == null;
    final nameCtrl = TextEditingController(text: prompt?.name ?? '');
    final contentCtrl = TextEditingController(text: prompt?.content ?? '');
    var previewMode = false;

    final result = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) {
          return AppFormDialog(
            title: isCreate ? 'Create system prompt' : 'Edit system prompt',
            icon: Icons.article_outlined,
            maxWidth: 760,
            maxHeight: 680,
            // The editor/preview pane fills the dialog and scrolls itself.
            scrollable: false,
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel'),
              ),
              ListenableBuilder(
                listenable: Listenable.merge([nameCtrl, contentCtrl]),
                builder: (context, _) {
                  final canSave =
                      nameCtrl.text.trim().isNotEmpty &&
                      contentCtrl.text.trim().isNotEmpty;
                  return AppButton(
                    label: 'Save',
                    onPressed: canSave
                        ? () => Navigator.pop(context, true)
                        : null,
                  );
                },
              ),
            ],
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: nameCtrl,
                  enabled: isCreate,
                  decoration: const InputDecoration(
                    labelText: 'Name',
                    hintText: 'e.g. assistant-v1',
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                Row(
                  children: [
                    const AdminFormSectionLabel('Prompt content'),
                    const Spacer(),
                    SegmentedButton<bool>(
                      style: SegmentedButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                      ),
                      segments: const [
                        ButtonSegment(
                          value: false,
                          label: Text('Edit'),
                          icon: Icon(Icons.edit_outlined, size: 15),
                        ),
                        ButtonSegment(
                          value: true,
                          label: Text('Preview'),
                          icon: Icon(Icons.visibility_outlined, size: 15),
                        ),
                      ],
                      selected: {previewMode},
                      onSelectionChanged: (s) =>
                          setState(() => previewMode = s.first),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Expanded(
                  child: previewMode
                      ? _MarkdownPreview(text: contentCtrl.text)
                      // No onChanged/setState here: rebuilding the dialog on
                      // every keystroke re-laid-out the entire editor, which is
                      // what made typing in a long prompt stutter. Only the
                      // Save button needs to react, and it listens directly.
                      : RepaintBoundary(
                          child: TextField(
                            controller: contentCtrl,
                            expands: true,
                            maxLines: null,
                            textAlignVertical: TextAlignVertical.top,
                            decoration: const InputDecoration(
                              hintText: 'Enter system prompt text…',
                              border: OutlineInputBorder(),
                              contentPadding: EdgeInsets.all(AppSpacing.md),
                            ),
                          ),
                        ),
                ),
              ],
            ),
          );
        },
      ),
    );

    if (result == true) {
      await widget.state.saveSystemPrompt(
        ManagedSystemPrompt(
          name: nameCtrl.text.trim(),
          content: contentCtrl.text,
        ),
      );
    }
  }
}

class _MarkdownPreview extends StatelessWidget {
  const _MarkdownPreview({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        border: Border.all(color: theme.colorScheme.outlineVariant),
        borderRadius: AppRadius.smAll,
      ),
      clipBehavior: Clip.antiAlias,
      child: text.trim().isEmpty
          ? Center(
              child: Text(
                'Nothing to preview',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.subtleForeground,
                ),
              ),
            )
          : RepaintBoundary(child: AppMarkdownScroll(data: text)),
    );
  }
}
