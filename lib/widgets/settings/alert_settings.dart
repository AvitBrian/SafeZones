import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../providers/settings_provider.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import 'emergency_contact_dialog.dart';
import 'settings_section.dart';
import '../../theme/app_icons.dart';

class AlertSettings extends StatelessWidget {
  const AlertSettings({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = Provider.of<SettingsProvider>(context);
    final style = settingsTextStyle(settings.darkMode);
    final accent = AppColors.accent(settings.darkMode);
    return Column(
      children: [
        ListTile(
          title: Text("Alert radius", style: style),
          subtitle: Text(
            "${settings.alertRadius.round()} meters",
            style: settingsSubtextStyle(settings.darkMode),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(
            left: AppSpacing.md,
            right: AppSpacing.md,
            bottom: AppSpacing.md,
          ),
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: accent,
              inactiveTrackColor: accent.withValues(alpha: 0.3),
              thumbColor: accent,
              overlayColor: accent.withValues(alpha: 0.1),
            ),
            child: Slider(
              value: settings.alertRadius,
              min: 5,
              max: 1000,
              divisions: 18,
              onChanged: (value) {
                settings.setAlertRadius(value);
              },
            ),
          ),
        ),
        SettingsDivider(darkMode: settings.darkMode),
        SwitchListTile.adaptive(
          title: Text("Alerts", style: style),
          value: settings.soundAlertsEnabled,
          onChanged: (value) {
            settings.setSoundAlertsEnabled(value);
          },
          activeThumbColor: accent,
        ),
        SettingsDivider(darkMode: settings.darkMode),
        ListTile(
          title: Text("Emergency contact", style: style),
          subtitle: Text(
            settings.emergencyContact.isEmpty
                ? "Not set"
                : settings.emergencyContact,
            style: settingsSubtextStyle(settings.darkMode),
          ),
          trailing: Icon(
            AppIcons.chevronRight,
            size: AppSizes.iconSmall,
            color: accent,
          ),
          onTap: () => showEmergencyContactDialog(context, settings),
        ),
      ],
    );
  }
}
