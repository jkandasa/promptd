import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:promptd_console/models/promptd_models.dart';
import 'package:promptd_console/pages/admin_console_page.dart';
import 'package:promptd_console/pages/scheduler_console_page.dart';
import 'package:promptd_console/pages/tools_console_page.dart';
import 'package:promptd_console/services/promptd_api_client.dart';
import 'package:promptd_console/services/session_store.dart';
import 'package:promptd_console/state/promptd_app_state.dart';
import 'package:promptd_console/theme/app_theme.dart';
import 'package:promptd_console/widgets/app_shell.dart';
import 'package:promptd_console/widgets/chat/chat_workspace.dart';
import 'package:promptd_console/widgets/common/app_ui.dart';

const _me = AuthMe(
  userId: 'alice',
  tenantId: 'default',
  roles: ['admin'],
  permissions: Permissions(
    chat: true,
    upload: true,
    admin: true,
    schedulesRead: true,
    schedulesWrite: true,
  ),
  superAdmin: true,
);

PromptdAppState _populatedState() {
  final state = PromptdAppState(
    api: PromptdApiClient(),
    sessionStore: SessionStore(),
  );
  state.me = _me;
  state.selectedConversationId = 'c1';
  state.messages = [
    ChatMessage(
      id: 'm0',
      role: 'user',
      content: 'How do I rotate the signing key?',
      sentAt: DateTime(2026),
    ),
    ChatMessage(
      id: 'm1',
      role: 'assistant',
      content: 'Generate a new key, deploy both, then revoke the old one.',
      sentAt: DateTime(2026),
    ),
  ];
  state.tools = const [
    ToolInfo(
      name: 'get_current_datetime',
      description: 'Returns the current date and time in ISO-8601.',
      parameters: {
        'properties': {
          'timezone': {'type': 'string', 'description': 'IANA timezone name'},
        },
        'required': ['timezone'],
      },
    ),
  ];
  state.schedules = [
    Schedule(
      id: 's1',
      name: 'nightly-digest',
      prompt: 'Summarise yesterday and post to the channel.',
      type: 'cron',
      cronExpr: '0 6 * * *',
      enabled: true,
      retainHistory: 0,
    ),
  ];
  state.adminAuthConfig = const AdminAuthConfig(
    users: [
      AdminUser(id: 'alice', tenantId: 'default', roles: ['admin']),
    ],
    roles: [AdminRole(name: 'admin', superAdmin: true)],
  );
  state.managedSystemPrompts = const [
    ManagedSystemPrompt(name: 'assistant', content: 'Be concise.'),
  ];
  return state;
}

Widget _shell({
  required PromptdAppState state,
  required ConsoleSection section,
  required ThemeData theme,
  required Widget child,
  double textScale = 1.0,
  String? error,
  VoidCallback? onDismissError,
}) {
  return MaterialApp(
    theme: theme,
    builder: (context, inner) => MediaQuery.withClampedTextScaling(
      minScaleFactor: textScale,
      maxScaleFactor: textScale,
      child: inner!,
    ),
    home: AppShell(
      section: section,
      themeMode: ThemeMode.light,
      me: _me,
      serverUrl: 'http://localhost:8080',
      loading: false,
      error: error,
      onDismissError: onDismissError,
      onSectionSelected: (_) {},
      onThemeModeChanged: (_) {},
      onRefresh: () async {},
      onLogout: () async {},
      onApiKeys: () {},
      child: child,
    ),
  );
}

Future<void> _pumpAt(WidgetTester tester, Size size, Widget app) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(app);
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  final pages =
      <
        String,
        ({ConsoleSection section, Widget Function(PromptdAppState) build})
      >{
        'chat': (
          section: ConsoleSection.chat,
          build: (s) => ChatWorkspace(state: s),
        ),
        'tools': (
          section: ConsoleSection.tools,
          build: (s) => ToolsConsolePage(state: s),
        ),
        'scheduler': (
          section: ConsoleSection.scheduler,
          build: (s) => SchedulerConsolePage(state: s),
        ),
        'admin': (
          section: ConsoleSection.admin,
          build: (s) => AdminConsolePage(state: s),
        ),
      };

  // Viewports that previously went unchecked. 844x390 is a phone in landscape,
  // which is what overflowed the chat page.
  final viewports = <String, ({Size size, double scale})>{
    'narrow 320x640': (size: const Size(320, 640), scale: 1.0),
    'phone 390x844': (size: const Size(390, 844), scale: 1.0),
    'phone @2x text': (size: const Size(390, 844), scale: 2.0),
    'landscape 844x390': (size: const Size(844, 390), scale: 1.0),
    'tablet 1024x768': (size: const Size(1024, 768), scale: 1.0),
  };

  for (final page in pages.entries) {
    for (final viewport in viewports.entries) {
      for (final mode in ['light', 'dark']) {
        testWidgets('${page.key} lays out on ${viewport.key} ($mode)', (
          tester,
        ) async {
          final state = _populatedState();
          await _pumpAt(
            tester,
            viewport.value.size,
            _shell(
              state: state,
              section: page.value.section,
              theme: mode == 'light' ? AppTheme.light() : AppTheme.dark(),
              textScale: viewport.value.scale,
              child: page.value.build(state),
            ),
          );
          expect(tester.takeException(), isNull);
        });
      }
    }
  }

  testWidgets('every section surfaces a failure, with retry and dismiss', (
    tester,
  ) async {
    for (final page in pages.entries) {
      var dismissed = false;
      final state = _populatedState();
      await _pumpAt(
        tester,
        const Size(390, 844),
        _shell(
          state: state,
          section: page.value.section,
          theme: AppTheme.light(),
          error: 'Connection refused',
          onDismissError: () => dismissed = true,
          child: page.value.build(state),
        ),
      );

      expect(
        find.text('Connection refused'),
        findsOneWidget,
        reason: '${page.key} swallowed the error',
      );
      expect(find.text('Retry'), findsOneWidget);

      await tester.tap(find.byTooltip('Dismiss'));
      await tester.pump();
      expect(dismissed, isTrue, reason: '${page.key} dismiss did not fire');
    }
  });

  testWidgets('the AI disclaimer only appears on chat', (tester) async {
    const text = 'AI can make mistakes. Verify important information.';

    for (final page in pages.entries) {
      final state = _populatedState();
      await _pumpAt(
        tester,
        const Size(390, 844),
        _shell(
          state: state,
          section: page.value.section,
          theme: AppTheme.light(),
          child: page.value.build(state),
        ),
      );
      expect(
        find.text(text),
        page.key == 'chat' ? findsOneWidget : findsNothing,
        reason: '${page.key}: disclaimer visibility is wrong',
      );
    }
  });

  testWidgets('system prompt Save enables without rebuilding the editor', (
    tester,
  ) async {
    // Save enablement moved off a per-keystroke setState onto a
    // ListenableBuilder, so it has to keep tracking both fields.
    final state = _populatedState();
    await _pumpAt(
      tester,
      const Size(1024, 768),
      _shell(
        state: state,
        section: ConsoleSection.admin,
        theme: AppTheme.light(),
        child: AdminConsolePage(state: state),
      ),
    );

    await tester.tap(find.byTooltip('Create system prompt'));
    await tester.pumpAndSettle();

    AppButton save() =>
        tester.widget<AppButton>(find.widgetWithText(AppButton, 'Save'));
    expect(save().onPressed, isNull, reason: 'empty form must not save');

    await tester.enterText(
      find.widgetWithText(TextField, 'Name'),
      'assistant-v2',
    );
    await tester.pump();
    expect(save().onPressed, isNull, reason: 'content is still empty');

    await tester.enterText(
      find.widgetWithText(TextField, 'Enter system prompt text…'),
      'Be concise and cite sources.',
    );
    await tester.pump();
    expect(save().onPressed, isNotNull);
  });

  testWidgets('a missing session does not crash the permission gates', (
    tester,
  ) async {
    // An expired token can clear `me` before the tree rebuilds.
    final state = _populatedState()..me = null;
    await _pumpAt(
      tester,
      const Size(390, 844),
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: Column(
            children: [
              Expanded(child: ChatWorkspace(state: state)),
              Expanded(child: SchedulerConsolePage(state: state)),
            ],
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });
}
