import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../providers/settings_provider.dart';
import '../../services/auth_service.dart';
import '../../theme/app_colors.dart';
import '../remove_flag_dialogs.dart';
import 'settings_section.dart';
import '../../theme/app_icons.dart';

class MyFlagsTile extends StatelessWidget {
  const MyFlagsTile({super.key});

  @override
  Widget build(BuildContext context) {
    final darkMode = context.watch<SettingsProvider>().darkMode;
    // Nullable: pages built without sign-in (such as tests) have no AuthService.
    final userId = context.watch<AuthService?>()?.currentUser?.uid;
    return ListTile(
      title: Text('Remove all my flags', style: settingsTextStyle(darkMode)),
      subtitle: Text(
        'To remove one flag, tap it on the map.',
        style: settingsSubtextStyle(darkMode),
      ),
      trailing: Icon(AppIcons.delete, color: AppColors.dangerText(darkMode)),
      enabled: userId != null,
      onTap: userId == null
          ? null
          : () => showRemoveAllFlagsDialog(context, userId),
    );
  }
}
