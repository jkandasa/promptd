import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:promptd_console/models/promptd_models.dart';
import 'package:promptd_console/theme/app_theme.dart';
import 'package:promptd_console/widgets/app_shell.dart';
import 'package:promptd_console/widgets/common/app_ui.dart';

double _luminance(Color c) => c.computeLuminance();

/// WCAG contrast ratio.
double _contrast(Color a, Color b) {
  final la = _luminance(a);
  final lb = _luminance(b);
  return (math.max(la, lb) + 0.05) / (math.min(la, lb) + 0.05);
}

/// Flattens [fg] over [bg] so alpha-blended foregrounds are measured fairly.
Color _over(Color fg, Color bg) => Color.alphaBlend(fg, bg);

void main() {
  // AppTheme pulls Montserrat through google_fonts, which reads the asset
  // bundle, so the binding has to exist before the schemes are built.
  TestWidgetsFlutterBinding.ensureInitialized();
  final themes = {'light': AppTheme.light(), 'dark': AppTheme.dark()};

  themes.forEach((name, theme) {
    final scheme = theme.colorScheme;

    test('$name scheme defines container roles explicitly', () {
      // ColorScheme silently falls back (`secondaryContainer ?? secondary`,
      // `surfaceContainerHighest ?? surface`, …). Any equality here means a
      // role was omitted, which is what made the nav indicator a slate pill
      // and every well invisible.
      expect(
        scheme.primaryContainer,
        isNot(scheme.primary),
        reason: 'primaryContainer fell back to primary',
      );
      expect(
        scheme.secondaryContainer,
        isNot(scheme.secondary),
        reason: 'secondaryContainer fell back to secondary',
      );
      expect(
        scheme.errorContainer,
        isNot(scheme.error),
        reason: 'errorContainer fell back to error',
      );
      expect(
        scheme.onSurfaceVariant,
        isNot(scheme.onSurface),
        reason: 'onSurfaceVariant fell back to onSurface',
      );
      for (final surface in {
        'surfaceContainerHighest': scheme.surfaceContainerHighest,
        'surfaceContainerHigh': scheme.surfaceContainerHigh,
        'surfaceContainer': scheme.surfaceContainer,
      }.entries) {
        expect(
          surface.value,
          isNot(scheme.surface),
          reason:
              '${surface.key} fell back to surface, so wells and chips '
              'built on it would be invisible',
        );
      }
    });

    test('$name selection is legible', () {
      // Selected nav destinations, segments, chips and rows all use this pair.
      expect(
        _contrast(theme.selectedForeground, theme.selectedFill),
        greaterThanOrEqualTo(4.5),
        reason: 'selected foreground on selected fill',
      );
      // ...and must be distinguishable from an unselected surface.
      expect(
        _contrast(theme.selectedFill, scheme.surface),
        greaterThanOrEqualTo(1.12),
        reason: 'selected fill vs plain surface',
      );
    });

    test('$name secondary text meets AA', () {
      expect(
        _contrast(_over(theme.mutedForeground, scheme.surface), scheme.surface),
        greaterThanOrEqualTo(4.5),
      );
      // Tertiary text is small-but-real copy; hold it to the 3:1 large-text bar.
      expect(
        _contrast(
          _over(theme.subtleForeground, scheme.surface),
          scheme.surface,
        ),
        greaterThanOrEqualTo(3.0),
      );
    });

    test('$name tertiary is usable as a foreground', () {
      // `colorScheme.tertiary` is used as an icon/label colour for trace
      // metrics; it used to be a pale fill in light and near-black in dark.
      expect(
        _contrast(scheme.tertiary, scheme.surface),
        greaterThanOrEqualTo(3.0),
      );
    });

    test('$name body text meets AA on every container surface', () {
      for (final bg in [
        scheme.surface,
        scheme.surfaceContainer,
        scheme.surfaceContainerHighest,
      ]) {
        expect(_contrast(scheme.onSurface, bg), greaterThanOrEqualTo(4.5));
      }
    });
  });

  testWidgets('bottom nav paints the shared selection fill', (tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    for (final entry in themes.entries) {
      await tester.pumpWidget(
        MaterialApp(
          theme: entry.value,
          home: AppShell(
            section: ConsoleSection.tools,
            themeMode: ThemeMode.light,
            me: const AuthMe(
              userId: 'alice',
              tenantId: 'default',
              roles: ['admin'],
              permissions: Permissions(admin: true),
              superAdmin: true,
            ),
            serverUrl: 'http://localhost:8080',
            loading: false,
            onSectionSelected: (_) {},
            onThemeModeChanged: (_) {},
            onRefresh: () async {},
            onLogout: () async {},
            onApiKeys: () {},
            child: const SizedBox.expand(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final bar = tester.widget<NavigationBar>(find.byType(NavigationBar));
      // Selection colours come from the theme, not a per-destination override.
      expect(
        bar.destinations.whereType<NavigationDestination>().every(
          (d) => d.selectedIcon == null,
        ),
        isTrue,
        reason: '${entry.key}: destination overrode selectedIcon',
      );
      expect(
        entry.value.navigationBarTheme.indicatorColor,
        entry.value.selectedFill,
        reason: '${entry.key}: indicator is not the shared selection fill',
      );
      expect(tester.takeException(), isNull);
    }
  });
}
