import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:promptd_console/models/promptd_models.dart';
import 'package:promptd_console/theme/app_theme.dart';
import 'package:promptd_console/widgets/app_shell.dart';
import 'package:promptd_console/widgets/common/app_ui.dart';

const _me = AuthMe(
  userId: 'alice',
  tenantId: 'default',
  roles: ['admin'],
  permissions: Permissions(admin: true),
  superAdmin: true,
);

Widget _shell() => MaterialApp(
  theme: AppTheme.light(),
  home: AppShell(
    section: ConsoleSection.chat,
    themeMode: ThemeMode.light,
    me: _me,
    serverUrl: 'http://localhost:8080',
    loading: false,
    onSectionSelected: (_) {},
    onThemeModeChanged: (_) {},
    onRefresh: () async {},
    onLogout: () async {},
    onApiKeys: () {},
    child: const SizedBox.expand(),
  ),
);

Future<void> _pumpAt(WidgetTester tester, Size size, Widget child) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(child);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('phone layout uses a bottom nav bar and no rail', (tester) async {
    await _pumpAt(tester, const Size(360, 740), _shell());

    expect(tester.takeException(), isNull);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(NavigationRail), findsNothing);
    // Every top-level section is reachable without opening a drawer.
    expect(find.text('Scheduler'), findsOneWidget);
    expect(find.text('Admin'), findsOneWidget);
  });

  testWidgets('desktop layout uses a rail and no bottom nav', (tester) async {
    await _pumpAt(tester, const Size(1400, 900), _shell());

    expect(tester.takeException(), isNull);
    expect(find.byType(NavigationBar), findsNothing);
  });

  for (final (name, size, expectFullScreen) in [
    ('phone', const Size(360, 740), true),
    ('desktop', const Size(1400, 900), false),
  ]) {
    testWidgets('AppFormDialog lays out on $name', (tester) async {
      await _pumpAt(
        tester,
        size,
        MaterialApp(
          theme: AppTheme.light(),
          home: Scaffold(
            body: AppFormDialog(
              title: 'Edit user',
              subtitle: 'alice',
              icon: Icons.person_outline_rounded,
              actions: [
                TextButton(onPressed: () {}, child: const Text('Cancel')),
                AppButton(label: 'Save', onPressed: () {}),
              ],
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (var i = 0; i < 12; i++)
                    TextField(decoration: InputDecoration(labelText: 'F$i')),
                ],
              ),
            ),
          ),
        ),
      );

      expect(tester.takeException(), isNull);
      // The SafeArea wraps the dialog surface, so its size is the card's.
      final surface = find.descendant(
        of: find.byType(Dialog),
        matching: find.byType(SafeArea),
      );
      final width = tester.getSize(surface).width;
      // Full screen on a phone, width-capped everywhere else.
      expect(
        expectFullScreen ? width == size.width : width <= 520,
        isTrue,
        reason: 'dialog surface was ${width}px wide at ${size.width}px',
      );
    });
  }

  testWidgets('panel header keeps its actions reachable on a phone', (
    tester,
  ) async {
    await _pumpAt(
      tester,
      const Size(360, 740),
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: AppPanel(
            header: AppPanelHeader(
              title: 'A schedule with a fairly long name',
              subtitle: '12 of 40 schedules',
              actions: [
                AppIconButton(
                  icon: Icons.refresh_rounded,
                  tooltip: 'Refresh',
                  onPressed: () {},
                ),
                AppIconButton(
                  icon: Icons.add_rounded,
                  tooltip: 'New',
                  variant: AppIconButtonVariant.tonal,
                  onPressed: () {},
                ),
              ],
            ),
            body: const SizedBox.expand(),
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
    for (final tooltip in ['Refresh', 'New']) {
      final size = tester.getSize(find.byTooltip(tooltip));
      expect(
        size.shortestSide,
        greaterThanOrEqualTo(AppSizes.touchTarget),
        reason: '"$tooltip" must meet the 48dp touch target on a phone',
      );
    }
  });
}
