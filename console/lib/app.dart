import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'pages/chat_console_page.dart';
import 'pages/admin_console_page.dart';
import 'pages/change_password_page.dart';
import 'pages/login_page.dart';
import 'pages/scheduler_console_page.dart';
import 'pages/tools_console_page.dart';
import 'services/promptd_api_client.dart';
import 'services/session_store.dart';
import 'state/promptd_app_state.dart';
import 'theme/app_theme.dart';
import 'widgets/app_shell.dart';
import 'widgets/common/state_selector.dart';
import 'widgets/user_api_keys_dialog.dart';

/// The slice of state the app chrome depends on.
///
/// A record so [StateSelector] can compare it by value: while a reply streams,
/// only `messages` changes, so the shell does not rebuild at all.
typedef _ShellState = ({
  bool initializing,
  bool authenticated,
  bool mustChangePassword,
  ConsoleSection section,
  bool loading,
  String userId,
  String serverUrl,
  String? error,
});

class PromptdConsoleApp extends StatefulWidget {
  const PromptdConsoleApp({super.key});

  @override
  State<PromptdConsoleApp> createState() => _PromptdConsoleAppState();
}

class _PromptdConsoleAppState extends State<PromptdConsoleApp> {
  static const _themeModeKey = 'promptd.console.themeMode';

  ThemeMode _themeMode = ThemeMode.light;
  late final PromptdAppState _state;

  @override
  void initState() {
    super.initState();
    _state = PromptdAppState(
      api: PromptdApiClient(),
      sessionStore: SessionStore(),
    )..initialize();
    _loadThemeMode();
  }

  Future<void> _loadThemeMode() async {
    final prefs = await SharedPreferences.getInstance();
    final value = prefs.getString(_themeModeKey);
    final mode = switch (value) {
      'dark' => ThemeMode.dark,
      'system' => ThemeMode.system,
      _ => ThemeMode.light,
    };
    if (!mounted) return;
    setState(() => _themeMode = mode);
  }

  Future<void> _showUserApiKeysDialog() async {
    await _state.refreshUserApiKeys();
    // Guarded by this State's own context, so `mounted` is the right check.
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (_) => UserApiKeysDialog(state: _state),
    );
  }

  Future<void> _setThemeMode(ThemeMode mode) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_themeModeKey, switch (mode) {
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
      ThemeMode.light => 'light',
    });
    if (!mounted) return;
    setState(() => _themeMode = mode);
  }

  _ShellState _readShellState() => (
    initializing: _state.initializing,
    authenticated: _state.isAuthenticated,
    mustChangePassword: _state.me?.mustChangePassword ?? false,
    section: _state.section,
    loading: _state.loadingData,
    userId: _state.me?.userId ?? '',
    serverUrl: _state.serverUrl,
    error: _state.error,
  );

  @override
  Widget build(BuildContext context) {
    final content = StateSelector<_ShellState>(
      listenable: _state,
      selector: _readShellState,
      builder: (context, shell) {
        if (shell.initializing) {
          return const _LoadingScreen();
        }
        if (!shell.authenticated) {
          return LoginPage(state: _state);
        }
        if (shell.mustChangePassword) {
          return ChangePasswordPage(state: _state);
        }
        return AppShell(
          section: shell.section,
          themeMode: _themeMode,
          me: _state.me!,
          serverUrl: shell.serverUrl,
          loading: shell.loading,
          error: shell.error,
          onDismissError: _state.clearError,
          onSectionSelected: _state.selectSection,
          onRefresh: _state.refreshSection,
          onLogout: _state.logout,
          onThemeModeChanged: _setThemeMode,
          onApiKeys: _showUserApiKeysDialog,
          // Only the page rebuilds on ordinary state changes.
          child: AnimatedBuilder(
            animation: _state,
            builder: (context, _) => switch (_state.section) {
              ConsoleSection.chat => ChatConsolePage(state: _state),
              ConsoleSection.scheduler => SchedulerConsolePage(state: _state),
              ConsoleSection.tools => ToolsConsolePage(state: _state),
              ConsoleSection.admin => AdminConsolePage(state: _state),
            },
          ),
        );
      },
    );

    return MaterialApp(
      title: 'Promptd Console',
      debugShowCheckedModeBanner: false,
      themeMode: _themeMode,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      // SelectionArea must sit *inside* `home` (below the MaterialApp's
      // Navigator/Overlay) — a SelectableRegion requires an Overlay ancestor,
      // so placing it in `builder` throws "No Overlay widget found". Chat
      // messages render their own selectable widgets; this covers the rest,
      // including schedule prompts and API key ids on mobile.
      home: SelectionArea(child: content),
    );
  }
}

class _LoadingScreen extends StatelessWidget {
  const _LoadingScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(body: Center(child: CircularProgressIndicator()));
  }
}
