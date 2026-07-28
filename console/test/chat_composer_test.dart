import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:promptd_console/models/promptd_models.dart';
import 'package:promptd_console/services/promptd_api_client.dart';
import 'package:promptd_console/services/session_store.dart';
import 'package:promptd_console/state/promptd_app_state.dart';
import 'package:promptd_console/theme/app_theme.dart';
import 'package:promptd_console/widgets/chat/chat_workspace.dart';

PromptdAppState _stateWith({required int messageCount}) {
  final state = PromptdAppState(
    api: PromptdApiClient(),
    sessionStore: SessionStore(),
  );
  state.me = const AuthMe(
    userId: 'alice',
    tenantId: 'default',
    roles: ['admin'],
    permissions: Permissions(chat: true, upload: true),
    superAdmin: false,
  );
  state.selectedConversationId = messageCount == 0 ? null : 'conv-1';
  state.messages = [
    for (var i = 0; i < messageCount; i++)
      ChatMessage(
        id: 'm$i',
        role: i.isEven ? 'user' : 'assistant',
        content: 'Message number $i',
        sentAt: DateTime(2026, 1, 1, 9, i),
      ),
  ];
  return state;
}

Future<void> _pump(
  WidgetTester tester,
  PromptdAppState state, {
  required Size size,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(body: ChatWorkspace(state: state)),
    ),
  );
  await tester.pumpAndSettle();
}

const _phone = Size(390, 844);
const _desktop = Size(1400, 900);

Finder get _composer => find.widgetWithText(TextField, 'Message Promptd');

void main() {
  testWidgets('phone hides the composer once a conversation has messages', (
    tester,
  ) async {
    await _pump(tester, _stateWith(messageCount: 4), size: _phone);

    expect(_composer, findsNothing, reason: 'composer should start collapsed');
    expect(find.byType(FloatingActionButton), findsOneWidget);

    // The floating button brings it back and focuses it.
    await tester.tap(find.byTooltip('Write a message'));
    await tester.pumpAndSettle();
    expect(_composer, findsOneWidget);
    expect(
      tester.widget<TextField>(_composer).focusNode?.hasFocus,
      isTrue,
      reason: 'expanding should open the keyboard',
    );

    // Dismissing the keyboard puts it away again.
    FocusManager.instance.primaryFocus!.unfocus();
    await tester.pumpAndSettle();
    expect(_composer, findsNothing);
    expect(find.byType(FloatingActionButton), findsOneWidget);
  });

  testWidgets('a half-written draft keeps the composer open', (tester) async {
    await _pump(tester, _stateWith(messageCount: 4), size: _phone);
    await tester.tap(find.byTooltip('Write a message'));
    await tester.pumpAndSettle();

    await tester.enterText(_composer, 'draft I am not done with');
    FocusManager.instance.primaryFocus!.unfocus();
    await tester.pumpAndSettle();

    expect(
      _composer,
      findsOneWidget,
      reason: 'collapsing here would hide the draft',
    );
    expect(find.text('draft I am not done with'), findsOneWidget);
  });

  testWidgets('empty conversation keeps the composer visible', (tester) async {
    await _pump(tester, _stateWith(messageCount: 0), size: _phone);

    expect(_composer, findsOneWidget);
    expect(
      find.byType(FloatingActionButton),
      findsNothing,
      reason: 'nothing to read yet, so there is nothing to toggle',
    );
  });

  testWidgets('composer stays pinned while a reply is streaming', (
    tester,
  ) async {
    // Stop lives on the send button, so the composer must not be hideable.
    final state = _stateWith(messageCount: 4)..sending = true;
    await _pump(tester, state, size: _phone);

    expect(_composer, findsOneWidget);
    expect(find.byType(FloatingActionButton), findsNothing);
  });

  testWidgets('desktop always shows the composer', (tester) async {
    await _pump(tester, _stateWith(messageCount: 4), size: _desktop);

    expect(_composer, findsOneWidget);
    expect(find.byType(FloatingActionButton), findsNothing);
  });
}
