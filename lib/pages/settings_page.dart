import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:safezones/pages/developer_page.dart';
import 'package:safezones/pages/privacy_policy_page.dart';

import '../screens/onboarding_screen.dart';
import '../utils/dev_tools.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../providers/settings_provider.dart';
import '../utils/next_screen.dart';
import '../widgets/readable_width.dart';
import '../widgets/settings/alert_settings.dart';
import '../widgets/settings/dark_mode_tile.dart';
import '../widgets/settings/flag_age_tile.dart';
import '../widgets/settings/map_provider_tile.dart';
import '../widgets/settings/my_flags_tile.dart';
import '../widgets/settings/settings_dialogs.dart';
import '../widgets/settings/settings_section.dart';
import '../theme/app_icons.dart';
import '../widgets/page_title.dart';

class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = Provider.of<SettingsProvider>(context);
    final darkMode = settings.darkMode;
    final style = settingsTextStyle(darkMode);
    final chevron = Icon(
      AppIcons.chevronRight,
      size: AppSizes.iconSmall,
      color: AppColors.accent(darkMode),
    );

    List<Widget> group(String title, Widget child, {Color? color}) => [
      SettingsHeader(title: title, darkMode: darkMode),
      SettingsCard(darkMode: darkMode, color: color, child: child),
      const SizedBox(height: AppSpacing.lg),
    ];

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: pageAppBar(darkMode, title: 'Settings'),
      extendBodyBehindAppBar: true,
      body: ListView(
        padding: pagePadding(context),
        children: [
          ReadableWidth(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ...group('Appearance', const DarkModeTile()),
                ...group('Map', const MapProviderTile()),
                ...group(
                  'Location',
                  SwitchListTile.adaptive(
                    title: Text('Real-time tracking', style: style),
                    subtitle: Text(
                      'Follows you on the map as you move',
                      style: settingsSubtextStyle(darkMode),
                    ),
                    value: settings.locationTracking,
                    onChanged: (value) async {
                      await settings.setLocationTracking(value);
                    },
                    activeThumbColor: AppColors.accent(darkMode),
                  ),
                ),
                ...group('Show flags from', const FlagAgeTile()),
                ...group('Your flags', const MyFlagsTile()),
                ...group(
                  'AI predictions',
                  SwitchListTile.adaptive(
                    title: Text('Show AI predictions', style: style),
                    value: settings.showAiPredictions,
                    onChanged: (value) async {
                      await settings.setShowAiPredictions(value);
                    },
                    activeThumbColor: AppColors.accent(darkMode),
                  ),
                ),
                ...group(
                  'Possible hazards',
                  SwitchListTile.adaptive(
                    title: Text('Show possible hazards', style: style),
                    subtitle: Text(
                      'Busy roads, steep ground, water and remote places '
                      'within 5 km, and safe places (police, hospitals, '
                      'cameras), worked out from map data',
                      style: settingsSubtextStyle(darkMode),
                    ),
                    value: settings.showHazards,
                    onChanged: settings.setShowHazards,
                    activeThumbColor: AppColors.accent(darkMode),
                  ),
                ),
                ...group('Alerts', const AlertSettings()),
                if (devToolsEnabled)
                  ...group(
                    'Developer',
                    ListTile(
                      title: Text(
                        'Test location and predictions',
                        style: style,
                      ),
                      trailing: chevron,
                      onTap: () => nextScreen(context, const DeveloperPage()),
                    ),
                  ),
                ...group(
                  'App',
                  Column(
                    children: [
                      ListTile(
                        title: Text('How SafeZones works', style: style),
                        trailing: chevron,
                        onTap: () => nextScreen(
                          context,
                          OnboardingScreen(
                            finishLabel: 'Done',
                            onFinished: () => Navigator.of(context).pop(),
                          ),
                        ),
                      ),
                      SettingsDivider(darkMode: darkMode),
                      ListTile(
                        title: Text('Privacy', style: style),
                        trailing: chevron,
                        onTap: () =>
                            nextScreen(context, const PrivacyPolicyPage()),
                      ),
                    ],
                  ),
                ),
                SettingsCard(
                  darkMode: darkMode,
                  color: AppColors.danger.withValues(alpha: 0.12),
                  child: ListTile(
                    title: Text(
                      'Delete account',
                      style: AppTextStyles.body.copyWith(
                        color: AppColors.dangerText(darkMode),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    subtitle: Text(
                      'Removes your account and your flags',
                      style: settingsSubtextStyle(darkMode),
                    ),
                    onTap: () => confirmDeleteAccount(context),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
