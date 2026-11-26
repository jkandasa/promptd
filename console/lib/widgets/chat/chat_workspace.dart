import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:file_picker/file_picker.dart';

import '../../models/promptd_models.dart';
import '../../state/promptd_app_state.dart';
import '../brand_mark.dart';
import '../common/app_ui.dart';
import '../search_select_field.dart';
import 'message_bubble.dart';

const _maxUploadBytes = 10 * 1024 * 1024;
const _maxUploadFiles = 10;

class ChatWorkspace extends StatefulWidget {
  const ChatWorkspace({super.key, required this.state, this.leading});

  final PromptdAppState state;
  final Widget? leading;

  @override
  State<ChatWorkspace> createState() => _ChatWorkspaceState();
}

class _ChatWorkspaceState extends State<ChatWorkspace> {
  final _inputController = TextEditingController();
  final _inputFocus = FocusNode();
  final _scrollController = ScrollController();
  List<UploadedFile> _uploadedFiles = const [];
  bool _uploading = false;
  int _lastMessageCount = 0;
  bool _lastSending = false;

  /// On a phone the composer is collapsed once a conversation has messages, so
  /// the transcript gets the whole card. A floating button brings it back.
  bool _composerExpanded = false;
  String? _lastConversationId;

  @override
  void dispose() {
    _inputController.dispose();
    _inputFocus.removeListener(_onFocusChange);
    _inputFocus.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _inputFocus.addListener(_onFocusChange);
  }

  /// Dismissing the keyboard (drag the transcript, or Android Back) puts the
  /// composer away again, so reading does not need a second deliberate tap. A
  /// half-written draft keeps it open.
  void _onFocusChange() {
    if (!mounted || _inputFocus.hasFocus || !_composerExpanded) return;
    if (_inputController.text.trim().isNotEmpty) return;
    setState(() => _composerExpanded = false);
  }

  void _expandComposer() {
    setState(() => _composerExpanded = true);
    // Focus after layout so the field exists before the keyboard is requested.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _inputFocus.requestFocus();
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final theme = Theme.of(context);
    final touch = AppBreakpoints.isTouchLayout(context);
    // Composer buttons overlay the field, so they need an explicit size; 34dp
    // was well under the 48dp Android touch target.
    final composerButton = touch ? 44.0 : 34.0;
    final inputLines = _inputLines(MediaQuery.sizeOf(context));
    final lineHeight = (theme.textTheme.bodyLarge?.fontSize ?? 16) * 1.45;
    final composerFooter = composerButton + 24;
    final inputMinHeight = (lineHeight * inputLines) + composerFooter;
    final canUpload = state.me?.permissions.upload ?? false;
    final canCompact =
        state.chatMode == 'chat' &&
        (state.uiConfig.compactConversation?.enabled ?? false) &&
        (state.me?.permissions.compactConversationWrite ?? false) &&
        (state.selectedConversationId != null || state.messages.isNotEmpty);

    // Pinned open whenever hiding it would strand the user: Stop lives on the
    // send button, and collapsing would hide pending attachments.
    final composerPinned =
        state.sending || _uploading || _uploadedFiles.isNotEmpty;
    final canCollapseComposer =
        AppBreakpoints.isCompactWindow(context) &&
        state.messages.isNotEmpty &&
        !composerPinned;
    final composerVisible = !canCollapseComposer || _composerExpanded;

    WidgetsBinding.instance.addPostFrameCallback(
      (_) => _scheduleScrollIfNeeded(state),
    );

    if (state.me?.permissions.chat != true) {
      return const Card(
        child: Center(child: Text('Chat access is not enabled for this user.')),
      );
    }

    return Card(
      child: Column(
        children: [
          _ChatToolbar(state: state, leading: widget.leading),
          const Divider(height: 1),
          Expanded(
            child: Stack(
              children: [
                Positioned.fill(
                  child:
                      state.loadingData &&
                          state.selectedConversationId != null &&
                          state.messages.isEmpty
                      ? const _ConversationLoadingState()
                      : state.messages.isEmpty
                      ? _EmptyChat(state: state, onPrompt: _send)
                      : ListView.separated(
                          controller: _scrollController,
                          cacheExtent: 3000,
                          keyboardDismissBehavior:
                              ScrollViewKeyboardDismissBehavior.onDrag,
                          // Extra bottom room when collapsed so the floating
                          // button never sits on top of the last message.
                          padding: EdgeInsets.fromLTRB(
                            18,
                            18,
                            18,
                            composerVisible ? 22 : 88,
                          ),
                          itemCount: state.messages.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 12),
                          itemBuilder: (context, index) {
                            return RepaintBoundary(
                              child: MessageBubble(
                                key: ValueKey(state.messages[index].id),
                                message: state.messages[index],
                                onDelete: state.deleteMessage,
                                onEdit: state.editMessage,
                                loadFileBytes: state.api.downloadFile,
                              ),
                            );
                          },
                        ),
                ),
                // Shown only while the composer is away — with it open, a
                // float here would cover the newest message.
                if (!composerVisible)
                  Positioned(
                    right: AppSpacing.lg,
                    bottom: AppSpacing.lg,
                    child: FloatingActionButton(
                      onPressed: _expandComposer,
                      tooltip: 'Write a message',
                      elevation: 2,
                      child: const Icon(Icons.edit_outlined),
                    ),
                  ),
              ],
            ),
          ),
          if (composerVisible) const Divider(height: 1),
          if (composerVisible)
            Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Shortcuts(
                    shortcuts: const {
                      SingleActivator(LogicalKeyboardKey.enter):
                          _SendMessageIntent(),
                      SingleActivator(LogicalKeyboardKey.numpadEnter):
                          _SendMessageIntent(),
                      SingleActivator(LogicalKeyboardKey.enter, shift: true):
                          _InsertNewlineIntent(),
                      SingleActivator(
                        LogicalKeyboardKey.numpadEnter,
                        shift: true,
                      ): _InsertNewlineIntent(),
                    },
                    child: Actions(
                      actions: {
                        _SendMessageIntent: CallbackAction<_SendMessageIntent>(
                          onInvoke: (_) {
                            if (!state.sending && !_uploading) {
                              _send(_inputController.text);
                            }
                            return null;
                          },
                        ),
                        _InsertNewlineIntent:
                            CallbackAction<_InsertNewlineIntent>(
                              onInvoke: (_) {
                                _insertNewline();
                                return null;
                              },
                            ),
                      },
                      child: Stack(
                        children: [
                          ConstrainedBox(
                            constraints: BoxConstraints(
                              minHeight: inputMinHeight,
                            ),
                            child: TextField(
                              controller: _inputController,
                              focusNode: _inputFocus,
                              style: theme.textTheme.bodyLarge,
                              minLines: inputLines,
                              maxLines: inputLines,
                              enabled: !_uploading,
                              autocorrect: true,
                              enableSuggestions: true,
                              spellCheckConfiguration:
                                  const SpellCheckConfiguration.disabled(),
                              keyboardType: TextInputType.multiline,
                              // A multiline soft keyboard shows a newline key, so
                              // asking for a "send" action would be a lie; the
                              // send button next to the field is the affordance.
                              textInputAction: touch
                                  ? TextInputAction.newline
                                  : TextInputAction.send,
                              onSubmitted: state.sending || _uploading
                                  ? null
                                  : _send,
                              decoration: InputDecoration(
                                hintText: 'Message Promptd',
                                contentPadding: EdgeInsets.fromLTRB(
                                  14,
                                  12,
                                  canCompact
                                      ? composerButton * 2 + 26
                                      : composerButton + 18,
                                  composerFooter,
                                ),
                              ),
                            ),
                          ),
                          if (canUpload)
                            Positioned(
                              left: AppSpacing.sm,
                              bottom: AppSpacing.sm,
                              child: SizedBox.square(
                                dimension: composerButton,
                                child: IconButton(
                                  tooltip: _uploading
                                      ? 'Uploading...'
                                      : 'Attach file',
                                  onPressed: state.sending || _uploading
                                      ? null
                                      : _pickFiles,
                                  iconSize: 20,
                                  padding: EdgeInsets.zero,
                                  icon: _uploading
                                      ? const SizedBox.square(
                                          dimension: 16,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        )
                                      : const Icon(Icons.attach_file_rounded),
                                ),
                              ),
                            ),
                          Positioned(
                            right: AppSpacing.sm,
                            bottom: AppSpacing.sm,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (canCompact) ...[
                                  SizedBox.square(
                                    dimension: composerButton,
                                    child: IconButton.filledTonal(
                                      tooltip: 'Compact conversation',
                                      onPressed: state.compacting
                                          ? null
                                          : () => _openCompactDialog(context),
                                      iconSize: 20,
                                      padding: EdgeInsets.zero,
                                      icon: state.compacting
                                          ? const SizedBox.square(
                                              dimension: 16,
                                              child: CircularProgressIndicator(
                                                strokeWidth: 2,
                                              ),
                                            )
                                          : const Icon(Icons.compress_rounded),
                                    ),
                                  ),
                                  const SizedBox(width: AppSpacing.sm),
                                ],
                                SizedBox.square(
                                  dimension: composerButton,
                                  child: Tooltip(
                                    message: state.sending
                                        ? 'Stop processing'
                                        : 'Send',
                                    child: FilledButton(
                                      onPressed: _uploading
                                          ? null
                                          : state.sending
                                          ? state.stopProcessing
                                          : () => _send(_inputController.text),
                                      style: FilledButton.styleFrom(
                                        padding: EdgeInsets.zero,
                                        backgroundColor: state.sending
                                            ? theme.colorScheme.error
                                            : null,
                                        foregroundColor: state.sending
                                            ? theme.colorScheme.onError
                                            : null,
                                        shape: RoundedRectangleBorder(
                                          borderRadius: AppRadius.mdAll,
                                        ),
                                      ),
                                      child: Icon(
                                        state.sending
                                            ? Icons.stop_rounded
                                            : Icons.send_rounded,
                                        size: 20,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_uploadedFiles.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final file in _uploadedFiles)
                          InputChip(
                            avatar: Icon(
                              file.isImage
                                  ? Icons.image_outlined
                                  : Icons.description_outlined,
                              size: 18,
                            ),
                            label: Text(
                              '${file.filename} (${_fmtFileSize(file.size)})',
                              overflow: TextOverflow.ellipsis,
                            ),
                            onDeleted: state.sending || _uploading
                                ? null
                                : () => _removeUploadedFile(file),
                            visualDensity: VisualDensity.compact,
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _pickFiles() async {
    final remaining = _maxUploadFiles - _uploadedFiles.length;
    if (remaining <= 0) {
      _showMessage('You can attach at most $_maxUploadFiles files');
      return;
    }
    final picked = await FilePicker.pickFiles();
    if (!mounted || picked.isEmpty) return;
    final incoming = picked.take(remaining).toList();
    if (picked.length > remaining) {
      _showMessage('You can attach at most $_maxUploadFiles files');
    }
    final oversized = <String>[];
    for (final file in incoming) {
      final length = file.lengthSync() ?? await file.length();
      if (!mounted) return;
      if (length != null && length > _maxUploadBytes) {
        oversized.add(file.name);
      }
    }
    if (oversized.isNotEmpty) {
      _showMessage('${oversized.join(', ')} exceed the 10 MB limit');
      return;
    }

    setState(() => _uploading = true);
    final uploaded = <UploadedFile>[];
    final failed = <String>[];
    final tooLarge = <String>[];
    try {
      for (final file in incoming) {
        try {
          final bytes = await file.readAsBytes();
          if (bytes.length > _maxUploadBytes) {
            tooLarge.add(file.name);
            continue;
          }
          uploaded.add(
            await widget.state.api.uploadFile(
              filename: file.name,
              bytes: bytes,
            ),
          );
        } catch (_) {
          failed.add(file.name);
        }
      }
      if (!mounted) return;
      setState(() => _uploadedFiles = [..._uploadedFiles, ...uploaded]);
      if (tooLarge.isNotEmpty) {
        _showMessage('${tooLarge.join(', ')} exceed the 10 MB limit');
      }
      if (failed.isNotEmpty) {
        _showMessage('Failed to upload: ${failed.join(', ')}');
      }
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  void _scheduleScrollIfNeeded(PromptdAppState state) {
    // Opening a different conversation starts collapsed again, so switching
    // history always lands on the transcript rather than the keyboard.
    if (state.selectedConversationId != _lastConversationId) {
      _lastConversationId = state.selectedConversationId;
      if (_composerExpanded && mounted) {
        setState(() => _composerExpanded = false);
      }
    }
    final messageCount = state.messages.length;
    final changed =
        messageCount != _lastMessageCount || state.sending != _lastSending;
    _lastMessageCount = messageCount;
    _lastSending = state.sending;
    if (!changed || messageCount == 0) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
  }

  void _scrollToBottom() {
    if (!_scrollController.hasClients) return;
    _scrollController.animateTo(
      _scrollController.position.maxScrollExtent,
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
    );
  }

  Future<void> _removeUploadedFile(UploadedFile file) async {
    setState(() {
      _uploadedFiles = [
        for (final item in _uploadedFiles)
          if (item.id != file.id) item,
      ];
    });
    await widget.state.api.deleteFile(file.id).catchError((_) {});
  }

  void _showMessage(String message) => showSnackBar(context, message);

  Future<void> _send(String text) async {
    final files = _uploadedFiles;
    if (text.trim().isEmpty && files.isEmpty) return;
    _inputController.clear();
    setState(() => _uploadedFiles = const []);
    await widget.state.sendMessage(text, files: files);
  }

  void _insertNewline() {
    final value = _inputController.value;
    final selection = value.selection;
    final start = selection.start < 0 ? value.text.length : selection.start;
    final end = selection.end < 0 ? value.text.length : selection.end;
    final text = value.text.replaceRange(start, end, '\n');
    _inputController.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: start + 1),
    );
  }

  int _inputLines(Size size) {
    // A landscape phone has ~390dp of height to share with the toolbar, the
    // transcript and the nav bar; a two-line composer overflowed it.
    if (size.height < 520) return 1;
    if (size.shortestSide < 520) return 2;
    if (size.width < 900 || size.height < 720) return 2;
    return 4;
  }

  Future<void> _openCompactDialog(BuildContext context) async {
    final promptController = TextEditingController(
      text: widget.state.uiConfig.compactConversation?.defaultPrompt ?? '',
    );
    String? selectedModel = widget.state.selectedModel;
    final shouldCompact = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AppFormDialog(
          title: 'Compact conversation',
          icon: Icons.compress_rounded,
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            AppButton(
              label: 'Compact',
              icon: Icons.compress_rounded,
              onPressed: () => Navigator.of(context).pop(true),
            ),
          ],
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: promptController,
                style: Theme.of(context).textTheme.bodyLarge,
                minLines: 4,
                maxLines: 8,
                decoration: const InputDecoration(labelText: 'Prompt'),
              ),
              const SizedBox(height: AppSpacing.md),
              SearchSelectField<String>(
                label: 'Model',
                width: double.infinity,
                value: selectedModel,
                enabled: widget.state.modelData.models.isNotEmpty,
                emptyText: 'No models',
                options: [
                  for (final model in widget.state.modelData.models)
                    SearchSelectOption(
                      value: model.id,
                      label: model.label,
                      subtitle: [
                        if (model.provider?.isNotEmpty == true) model.provider!,
                        model.id,
                      ].join(' · '),
                    ),
                ],
                onChanged: (value) => selectedModel = value,
              ),
            ],
          ),
        );
      },
    );
    if (shouldCompact == true) {
      await widget.state.compactConversation(
        prompt: promptController.text,
        model: selectedModel,
      );
    }
    promptController.dispose();
  }
}

class _SendMessageIntent extends Intent {
  const _SendMessageIntent();
}

class _InsertNewlineIntent extends Intent {
  const _InsertNewlineIntent();
}

class _ChatToolbar extends StatelessWidget {
  const _ChatToolbar({required this.state, this.leading});

  final PromptdAppState state;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final providers = state.modelData.providers;
    final models = state.availableModels;
    final prompts = state.uiConfig.systemPrompts;

    return LayoutBuilder(
      builder: (context, constraints) {
        // The expanded toolbar needs room for three pickers plus three
        // buttons; below `expanded` it collapses to a summary row + sheet.
        if (AppBreakpoints.classify(constraints.maxWidth).index <
            AppWidthClass.expanded.index) {
          return _CompactChatToolbar(
            state: state,
            leading: leading,
            providers: providers,
            models: models,
            prompts: prompts,
          );
        }
        return _ExpandedChatToolbar(
          state: state,
          leading: leading,
          providers: providers,
          models: models,
          prompts: prompts,
        );
      },
    );
  }
}

class _ExpandedChatToolbar extends StatelessWidget {
  const _ExpandedChatToolbar({
    required this.state,
    required this.providers,
    required this.models,
    required this.prompts,
    this.leading,
  });

  final PromptdAppState state;
  final List<dynamic> providers;
  final List<dynamic> models;
  final List<dynamic> prompts;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(12),
      child: Wrap(
        spacing: 10,
        runSpacing: 10,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          ?leading,
          AppIconButton(
            icon: Icons.add_rounded,
            tooltip: 'New chat',
            variant: AppIconButtonVariant.tonal,
            onPressed: state.startNewConversation,
          ),
          SegmentedButton<String>(
            segments: const [
              ButtonSegment(
                value: 'chat',
                icon: Icon(Icons.chat_bubble_outline_rounded),
                label: Text('Chat'),
              ),
              ButtonSegment(
                value: 'image_generation',
                icon: Icon(Icons.image_outlined),
                label: Text('Image'),
              ),
            ],
            selected: {state.chatMode},
            onSelectionChanged: (value) => state.selectChatMode(value.first),
          ),
          SearchSelectField<String>(
            label: 'System prompt',
            width: 240,
            value:
                prompts.any(
                  (prompt) => prompt.name == state.selectedSystemPrompt,
                )
                ? state.selectedSystemPrompt
                : null,
            enabled: prompts.isNotEmpty,
            emptyText: 'No prompts',
            options: [
              for (final prompt in prompts)
                SearchSelectOption(value: prompt.name, label: prompt.name),
            ],
            onChanged: state.selectSystemPrompt,
          ),
          SearchSelectField<String>(
            label: 'Provider',
            width: 190,
            value: state.selectedProvider ?? '',
            enabled: providers.isNotEmpty,
            emptyText: 'No providers',
            options: [
              const SearchSelectOption(
                value: '',
                label: 'Auto',
                subtitle: 'Server selects provider',
              ),
              for (final provider in providers)
                SearchSelectOption(
                  value: provider.name,
                  label: provider.name,
                  subtitle:
                      '${provider.count} models'
                      '${provider.source == null ? '' : ' · ${provider.source}'}',
                ),
            ],
            onChanged: state.selectProvider,
          ),
          SearchSelectField<String>(
            label: 'Model',
            width: 300,
            value: models.any((model) => model.id == state.selectedModel)
                ? state.selectedModel
                : '',
            enabled: models.isNotEmpty,
            emptyText: 'No models',
            options: [
              const SearchSelectOption(
                value: '',
                label: 'Auto',
                subtitle: 'Use server/model default',
              ),
              for (final model in models)
                SearchSelectOption(
                  value: model.id,
                  label: model.label,
                  subtitle: [
                    if (model.provider?.isNotEmpty == true) model.provider!,
                    model.id,
                    if (model.source?.isNotEmpty == true) model.source!,
                  ].join(' · '),
                ),
            ],
            onChanged: state.selectModel,
          ),
          const SizedBox(width: AppSpacing.xs),
          AppIconButton(
            icon: Icons.manage_search_rounded,
            tooltip: 'Discover models',
            onPressed: () => state.refreshModels(discover: true),
          ),
        ],
      ),
    );
  }
}

class _CompactChatToolbar extends StatelessWidget {
  const _CompactChatToolbar({
    required this.state,
    required this.providers,
    required this.models,
    required this.prompts,
    this.leading,
  });

  final PromptdAppState state;
  final List<dynamic> providers;
  final List<dynamic> models;
  final List<dynamic> prompts;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final modeLabel = state.chatMode == 'image_generation' ? 'Image' : 'Chat';
    final provider = state.selectedProvider?.isNotEmpty == true
        ? state.selectedProvider!
        : 'Provider';
    final model =
        models
            .where((model) => model.id == state.selectedModel)
            .map((model) => model.label)
            .firstOrNull ??
        'Model';
    final prompt = state.selectedSystemPrompt?.isNotEmpty == true
        ? state.selectedSystemPrompt!
        : 'System prompt';

    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: 6,
      ),
      child: Row(
        children: [
          ?leading,
          AppIconButton(
            icon: Icons.add_rounded,
            tooltip: 'New chat',
            variant: AppIconButtonVariant.tonal,
            dense: true,
            onPressed: state.startNewConversation,
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: InkWell(
              borderRadius: AppRadius.mdAll,
              mouseCursor: SystemMouseCursors.click,
              onTap: () => _openSettingsSheet(context),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: AppSpacing.sm,
                ),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest.withValues(
                    alpha: 0.72,
                  ),
                  borderRadius: AppRadius.mdAll,
                  border: Border.all(color: theme.colorScheme.outlineVariant),
                ),
                child: Row(
                  children: [
                    Icon(
                      state.chatMode == 'image_generation'
                          ? Icons.image_outlined
                          : Icons.chat_bubble_outline_rounded,
                      size: 18,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            modeLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelLarge,
                          ),
                          Text(
                            '$prompt · $provider · $model',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.mutedForeground,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    Icon(
                      Icons.tune_rounded,
                      size: 18,
                      color: theme.mutedForeground,
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.xs),
          AppIconButton(
            icon: Icons.manage_search_rounded,
            tooltip: 'Discover models',
            dense: true,
            onPressed: () => state.refreshModels(discover: true),
          ),
        ],
      ),
    );
  }

  Future<void> _openSettingsSheet(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                12,
                16,
                16 + MediaQuery.viewInsetsOf(context).bottom,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Text(
                          'Chat settings',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const Spacer(),
                        AppIconButton(
                          icon: Icons.close_rounded,
                          tooltip: 'Close',
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(
                          value: 'chat',
                          icon: Icon(Icons.chat_bubble_outline_rounded),
                          label: Text('Chat'),
                        ),
                        ButtonSegment(
                          value: 'image_generation',
                          icon: Icon(Icons.image_outlined),
                          label: Text('Image'),
                        ),
                      ],
                      selected: {state.chatMode},
                      onSelectionChanged: (value) {
                        state.selectChatMode(value.first);
                        setSheetState(() {});
                      },
                    ),
                    const SizedBox(height: 12),
                    SearchSelectField<String>(
                      label: 'System prompt',
                      width: double.infinity,
                      value:
                          prompts.any(
                            (prompt) =>
                                prompt.name == state.selectedSystemPrompt,
                          )
                          ? state.selectedSystemPrompt
                          : null,
                      enabled: prompts.isNotEmpty,
                      emptyText: 'No prompts',
                      options: [
                        for (final prompt in prompts)
                          SearchSelectOption(
                            value: prompt.name,
                            label: prompt.name,
                          ),
                      ],
                      onChanged: (value) {
                        state.selectSystemPrompt(value);
                        setSheetState(() {});
                      },
                    ),
                    const SizedBox(height: 10),
                    SearchSelectField<String>(
                      label: 'Provider',
                      width: double.infinity,
                      value: state.selectedProvider ?? '',
                      enabled: providers.isNotEmpty,
                      emptyText: 'No providers',
                      options: [
                        const SearchSelectOption(
                          value: '',
                          label: 'Auto',
                          subtitle: 'Server selects provider',
                        ),
                        for (final provider in providers)
                          SearchSelectOption(
                            value: provider.name,
                            label: provider.name,
                            subtitle:
                                '${provider.count} models'
                                '${provider.source == null ? '' : ' · ${provider.source}'}',
                          ),
                      ],
                      onChanged: (value) {
                        state.selectProvider(value);
                        setSheetState(() {});
                      },
                    ),
                    const SizedBox(height: 10),
                    SearchSelectField<String>(
                      label: 'Model',
                      width: double.infinity,
                      value:
                          models.any((model) => model.id == state.selectedModel)
                          ? state.selectedModel
                          : '',
                      enabled: models.isNotEmpty,
                      emptyText: 'No models',
                      options: [
                        const SearchSelectOption(
                          value: '',
                          label: 'Auto',
                          subtitle: 'Use server/model default',
                        ),
                        for (final model in models)
                          SearchSelectOption(
                            value: model.id,
                            label: model.label,
                            subtitle: [
                              if (model.provider?.isNotEmpty == true)
                                model.provider!,
                              model.id,
                              if (model.source?.isNotEmpty == true)
                                model.source!,
                            ].join(' · '),
                          ),
                      ],
                      onChanged: (value) {
                        state.selectModel(value);
                        setSheetState(() {});
                      },
                    ),
                    const SizedBox(height: 14),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

String _fmtFileSize(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).round()} KB';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}

class _ConversationLoadingState extends StatelessWidget {
  const _ConversationLoadingState();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const CircularProgressIndicator(),
          const SizedBox(height: 12),
          Text(
            'Loading conversation...',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.mutedForeground,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyChat extends StatelessWidget {
  const _EmptyChat({required this.state, required this.onPrompt});

  final PromptdAppState state;
  final ValueChanged<String> onPrompt;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final suggestions = state.uiConfig.promptSuggestions;
    final isImageMode = state.chatMode == 'image_generation';

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          center: const Alignment(0, -0.9),
          radius: 0.9,
          colors: [
            theme.colorScheme.primary.withValues(
              alpha: theme.brightness == Brightness.dark ? 0.12 : 0.07,
            ),
            Colors.transparent,
          ],
        ),
      ),
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 72),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const BrandMark(size: 80, glow: true),
              const SizedBox(height: 18),
              Text(
                state.uiConfig.welcomeTitle,
                style: theme.textTheme.headlineMedium,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 6),
              Text(
                'Promptd · AI Assistant',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.mutedForeground,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 620),
                child: Text(
                  isImageMode
                      ? 'Describe the image you want to create, or attach an image and describe how it should be transformed.'
                      : 'Start with a prompt below or type your own request. Ask for debugging, code changes, summaries, or planning help.',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.mutedForeground,
                    height: 1.45,
                  ),
                ),
              ),
              if (suggestions.isNotEmpty) ...[
                const SizedBox(height: 22),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  alignment: WrapAlignment.center,
                  children: [
                    for (final suggestion in suggestions)
                      ActionChip(
                        onPressed: () => onPrompt(suggestion),
                        label: Text(suggestion),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
