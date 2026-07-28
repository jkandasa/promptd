import 'package:flutter/material.dart';

import '../state/promptd_app_state.dart';
import 'common/api_keys_dialog.dart';

/// The signed-in user's own API keys. All of the UI lives in [ApiKeysDialog],
/// which the admin "user → API keys" dialog shares.
class UserApiKeysDialog extends StatelessWidget {
  const UserApiKeysDialog({super.key, required this.state});

  final PromptdAppState state;

  @override
  Widget build(BuildContext context) {
    return ApiKeysDialog(
      title: 'My API Keys',
      subtitle: state.me?.userId ?? '',
      listenable: state,
      keys: () => state.userApiKeys,
      onGenerate: ({required description, required expiresAt}) => state
          .userGenerateApiKey(description: description, expiresAt: expiresAt),
      onDelete: (key) => state.userDeleteApiKey(key.id),
      onToggleDisabled: (key) => state.userUpdateApiKey(
        key.id,
        description: key.description,
        disabled: !key.disabled,
        expiresAt: key.expiresAt ?? '',
      ),
    );
  }
}
