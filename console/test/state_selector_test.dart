import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:promptd_console/widgets/common/state_selector.dart';

class _Model extends ChangeNotifier {
  int chrome = 0;
  int transcript = 0;

  void bumpTranscript() {
    transcript++;
    notifyListeners();
  }

  void bumpChrome() {
    chrome++;
    notifyListeners();
  }
}

void main() {
  testWidgets('only rebuilds when the selected slice changes', (tester) async {
    final model = _Model();
    var builds = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: StateSelector<int>(
          listenable: model,
          selector: () => model.chrome,
          builder: (context, value) {
            builds++;
            return Text('chrome $value', textDirection: TextDirection.ltr);
          },
        ),
      ),
    );
    expect(builds, 1);

    // Streaming a reply notifies repeatedly without touching the chrome slice.
    for (var i = 0; i < 25; i++) {
      model.bumpTranscript();
    }
    await tester.pump();
    expect(
      builds,
      1,
      reason: 'chrome rebuilt for state it does not read',
    );

    model.bumpChrome();
    await tester.pump();
    expect(builds, 2);
    expect(find.text('chrome 1'), findsOneWidget);
  });

  testWidgets('detaches its listener on dispose', (tester) async {
    final model = _Model();
    await tester.pumpWidget(
      MaterialApp(
        home: StateSelector<int>(
          listenable: model,
          selector: () => model.chrome,
          builder: (_, value) => Text('$value'),
        ),
      ),
    );

    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    model.bumpChrome(); // Must not throw against a disposed State.
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
