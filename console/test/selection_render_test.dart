import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:promptd_console/widgets/common/app_markdown.dart';
import 'package:promptd_console/widgets/common/app_ui.dart';

// The chat/detail widgets must render without assertions inside the app-wide
// SelectionArea, *and* defer their selection to it so a drag runs down the page
// the way it does in a browser rather than stopping at each block.

const _doc =
    'First paragraph.\n\n'
    'Second paragraph with **bold** and a [link](https://example.com).\n\n'
    '- item one\n- item two';

Future<void> _pump(WidgetTester tester, Widget child) async {
  await tester.pumpWidget(MaterialApp(home: Scaffold(body: child)));
  await tester.pumpAndSettle();
}

/// Simulates a real left-click drag with a mouse and returns what got selected.
Future<String?> _dragSelect(
  WidgetTester tester,
  Widget child, {
  required Offset from,
  required Offset to,
}) async {
  SelectedContent? captured;
  await tester.pumpWidget(
    MaterialApp(
      home: SelectionArea(
        onSelectionChanged: (content) => captured = content,
        child: Scaffold(body: child),
      ),
    ),
  );
  await tester.pumpAndSettle();

  final gesture = await tester.startGesture(
    from,
    kind: PointerDeviceKind.mouse,
    buttons: kPrimaryMouseButton,
  );
  await tester.pump(const Duration(milliseconds: 40));
  for (var i = 1; i <= 6; i++) {
    await gesture.moveTo(Offset.lerp(from, to, i / 6)!);
    await tester.pump(const Duration(milliseconds: 16));
  }
  await gesture.up();
  await tester.pumpAndSettle();
  return captured?.plainText;
}

void main() {
  testWidgets('inside a SelectionArea, nothing owns its own selection', (
    tester,
  ) async {
    await _pump(
      tester,
      const SelectionArea(
        child: Column(
          children: [
            AppMarkdown(data: _doc),
            AppSelectableText('A plain user message.'),
          ],
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    // A nested SelectableText registers an independent selection, so dragging
    // would stop at every block instead of running down the page.
    expect(
      find.byType(SelectableText),
      findsNothing,
      reason: 'nested SelectableText breaks page-wide selection',
    );
    expect(find.text('A plain user message.'), findsOneWidget);
  });

  testWidgets('outside a SelectionArea, text stays selectable on its own', (
    tester,
  ) async {
    await _pump(
      tester,
      const Column(
        children: [
          AppMarkdown(data: _doc),
          AppSelectableText('A plain user message.'),
        ],
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.byType(SelectableText), findsWidgets);
  });

  testWidgets('AppFormDialog brings its own selection scope', (tester) async {
    // Dialog routes sit beside `home`, so the app-level area does not reach
    // them.
    await _pump(
      tester,
      const AppFormDialog(
        title: 'Details',
        child: AppSelectableText('token-abc-123'),
      ),
    );

    expect(
      find.descendant(
        of: find.byType(AppFormDialog),
        matching: find.byType(SelectionArea),
      ),
      findsOneWidget,
    );
    expect(find.byType(SelectableText), findsNothing);
  });

  group('click-and-drag', () {
    // The regression this guards: a SelectableText nested inside a
    // SelectionArea swallows the drag entirely, so only the tap path
    // (double-click to select a word) survives. Dragging produced nothing.
    testWidgets('drags select the exact portion under the pointer', (
      tester,
    ) async {
      final selected = await _dragSelect(
        tester,
        const Padding(
          padding: EdgeInsets.all(40),
          child: AppSelectableText(
            'Alpha bravo charlie delta echo foxtrot golf',
          ),
        ),
        from: const Offset(45, 50),
        to: const Offset(240, 50),
      );

      expect(selected, isNotNull, reason: 'mouse drag selected nothing');
      expect(selected, isNot(isEmpty));
      // A partial selection, not the whole paragraph.
      expect(
        selected!.length,
        lessThan('Alpha bravo charlie delta echo foxtrot golf'.length),
      );
    });

    testWidgets('drags run across markdown blocks', (tester) async {
      final selected = await _dragSelect(
        tester,
        const Padding(
          padding: EdgeInsets.all(40),
          child: AppMarkdown(data: 'First para.\n\nSecond para.'),
        ),
        from: const Offset(45, 50),
        to: const Offset(300, 110),
      );

      expect(selected, contains('First'));
      expect(
        selected,
        contains('Second'),
        reason: 'selection stopped at the block boundary',
      );
    });

    testWidgets('a tappable row does not block selection', (tester) async {
      // Schedule tiles, conversation tiles and tool rows all wrap their text
      // in an InkWell.
      final selected = await _dragSelect(
        tester,
        Padding(
          padding: const EdgeInsets.all(40),
          child: Material(
            child: InkWell(
              onTap: () {},
              onDoubleTap: () {},
              child: const Padding(
                padding: EdgeInsets.all(8),
                child: Text('Alpha bravo charlie delta echo foxtrot golf'),
              ),
            ),
          ),
        ),
        from: const Offset(55, 58),
        to: const Offset(300, 58),
      );

      expect(selected, isNotNull);
      expect(selected, isNot(isEmpty));
    });
  });

  testWidgets('long documents lay out lazily when scrollable', (tester) async {
    tester.view.physicalSize = const Size(600, 400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final long = List.generate(400, (i) => 'Paragraph number $i.').join('\n\n');

    // Wrapped like the real prompt preview, which lives inside a dialog's
    // SelectionArea and so renders plain RichText blocks.
    await _pump(tester, SelectionArea(child: AppMarkdownScroll(data: long)));
    final lazy = find.byType(RichText).evaluate().length;

    await _pump(
      tester,
      SelectionArea(
        child: SingleChildScrollView(child: AppMarkdown(data: long)),
      ),
    );
    final eager = find.byType(RichText).evaluate().length;

    // Laying out every block on every frame is what made a large system prompt
    // scroll badly.
    expect(
      lazy,
      lessThan(eager ~/ 4),
      reason: 'scrolling markdown laid out $lazy of $eager blocks',
    );
  });
}
