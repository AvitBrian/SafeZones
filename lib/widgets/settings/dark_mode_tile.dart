import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../providers/settings_provider.dart';
import '../../theme/app_colors.dart';
import 'settings_section.dart';
import '../../theme/app_icons.dart';

class DarkModeTile extends StatelessWidget {
  const DarkModeTile({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    return SwitchListTile.adaptive(
      title: Text("Dark mode", style: settingsTextStyle(settings.darkMode)),
      value: settings.darkMode,
      onChanged: settings.setDarkMode,
      activeThumbColor: AppColors.accent(settings.darkMode),
      thumbIcon: WidgetStateProperty.resolveWith(
        (states) => Icon(
          states.contains(WidgetState.selected) ? AppIcons.moon : AppIcons.sun,
        ),
      ),
    );
  }
}
