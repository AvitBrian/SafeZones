import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../map/map_backend.dart';
import '../../providers/settings_provider.dart';
import '../../theme/app_colors.dart';
import 'settings_section.dart';

class MapProviderTile extends StatelessWidget {
  static const String googleUnavailableReason =
      'Add Google keys to enable; see README';

  const MapProviderTile({super.key});

  @override
  Widget build(BuildContext context) {
    final settings = Provider.of<SettingsProvider>(context);
    final style = settingsTextStyle(settings.darkMode);
    return Column(
      children: [
        RadioGroup<MapBackend>(
          groupValue: settings.effectiveMapBackend,
          onChanged: (value) {
            if (value != null) settings.setMapBackend(value);
          },
          child: Column(
            children: [
              for (final backend in MapBackend.values)
                RadioListTile<MapBackend>(
                  title: Text(backend.label, style: style),
                  subtitle:
                      backend == MapBackend.google &&
                          !settings.googleMapsAvailable
                      ? Text(
                          googleUnavailableReason,
                          style: settingsSubtextStyle(settings.darkMode),
                        )
                      : null,
                  value: backend,
                  enabled:
                      backend != MapBackend.google ||
                      settings.googleMapsAvailable,
                  activeColor: AppColors.accent(settings.darkMode),
                ),
            ],
          ),
        ),
        SettingsDivider(darkMode: settings.darkMode),
        SwitchListTile.adaptive(
          title: Text('3D view', style: style),
          subtitle: Text(
            settings.effectiveMapBackend == MapBackend.google
                ? 'Keeps the map tilted with 3D buildings'
                : 'Google Maps only',
            style: settingsSubtextStyle(settings.darkMode),
          ),
          value:
              settings.map3d &&
              settings.effectiveMapBackend == MapBackend.google,
          onChanged: settings.effectiveMapBackend == MapBackend.google
              ? settings.setMap3d
              : null,
          activeThumbColor: AppColors.accent(settings.darkMode),
        ),
      ],
    );
  }
}
