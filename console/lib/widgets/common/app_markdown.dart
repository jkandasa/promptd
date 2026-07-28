import 'package:flutter/material.dart';
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';

import '../../theme/app_dimens.dart';
import '../../theme/app_theme.dart';

/// Markdown rendered with the console's shared stylesheet.
///
/// Chat bubbles, trace blocks, schedule execution responses and the
/// system-prompt preview each used to build their own [MarkdownStyleSheet],
/// which is why code blocks had three different corner radii and headings
/// three different scales. They all go through this now.
class AppMarkdown extends StatelessWidget {
  const AppMarkdown({
    super.key,
    required this.data,
    this.baseStyle,
    this.foreground,
    this.selectable = true,
    this.onTapLink,
  });

  final String data;

  /// Body text style; defaults to `bodyMedium`.
  final TextStyle? baseStyle;

  /// Overrides the text colour — used by chat bubbles, whose background is
  /// not the surface colour.
  final Color? foreground;

  final bool selectable;
  final MarkdownTapLinkCallback? onTapLink;

  static MarkdownStyleSheet styleSheetFor(
    ThemeData theme, {
    TextStyle? baseStyle,
    Color? foreground,
  }) {
    final base = baseStyle ?? theme.textTheme.bodyMedium;
    return MarkdownStyleSheet.fromTheme(theme).copyWith(
      p: base?.copyWith(color: foreground, height: 1.55),
      a: base?.copyWith(
        color: theme.colorScheme.primary,
        decoration: TextDecoration.underline,
        height: 1.55,
      ),
      h1: theme.textTheme.titleLarge?.copyWith(color: foreground),
      h2: theme.textTheme.titleMedium?.copyWith(color: foreground),
      h3: theme.textTheme.titleSmall?.copyWith(color: foreground),
      listBullet: base?.copyWith(color: foreground, height: 1.55),
      blockSpacing: AppSpacing.sm,
      code: base?.copyWith(
        fontFamily: AppTheme.codeFontFamily,
        color: foreground,
        backgroundColor: theme.colorScheme.surfaceContainerHighest,
      ),
      codeblockDecoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: AppRadius.smAll,
        border: Border.all(color: theme.colorScheme.outlineVariant),
      ),
      blockquoteDecoration: BoxDecoration(
        border: Border(
          left: BorderSide(color: theme.colorScheme.primary, width: 3),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return MarkdownBody(
      data: data,
      // Each block renders as a SelectableText so multi-paragraph selection
      // works; flutter_markdown lays inline spans out in a Wrap, which an
      // ancestor SelectionArea cannot extend a selection across.
      selectable: selectable,
      onTapLink: onTapLink,
      styleSheet: styleSheetFor(
        theme,
        baseStyle: baseStyle,
        foreground: foreground,
      ),
    );
  }
}
