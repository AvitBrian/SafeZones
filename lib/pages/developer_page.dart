import 'package:material_ui/material_ui.dart';

import '../widgets/readable_width.dart';

import 'package:latlong2/latlong.dart' show LatLng;
import 'package:provider/provider.dart';

import '../models/prediction_diagnostics.dart';
import '../services/hazard_source.dart' show HazardPart;
import '../providers/dev_settings.dart';
import '../providers/map_provider.dart';
import '../providers/settings_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../widgets/page_title.dart';
import '../widgets/settings/settings_section.dart';
import '../theme/app_icons.dart';

/// Debug builds only, or with DEV_TOOLS=true.
class DeveloperPage extends StatelessWidget {
  const DeveloperPage({super.key});

  static const Map<String, LatLng> places = {
    'City centre': LatLng(-1.9441, 30.0619),
    'Nyabugogo': LatLng(-1.9390, 30.0450),
    'Kimironko': LatLng(-1.9453, 30.1264),
    'Remera': LatLng(-1.9553, 30.1190),
  };

  static String _format(LatLng point) =>
      '${point.latitude.toStringAsFixed(5)}, ${point.longitude.toStringAsFixed(5)}';

  @override
  Widget build(BuildContext context) {
    final dev = context.watch<DevSettings>();
    final map = context.watch<MapProvider>();
    final dark = context.watch<SettingsProvider>().darkMode;
    final style = settingsTextStyle(dark);
    final test = dev.testLocation;
    final centre = map.currentCameraCenter;
    final counts = PredictionDiagnostics.of(map.zones, DateTime.now());

    Widget place(String name, LatLng point) => ListTile(
      title: Text(name, style: style),
      subtitle: Text(_format(point), style: style),
      trailing: test == point
          ? Icon(AppIcons.check, color: AppColors.accent(dark))
          : null,
      onTap: () => dev.setTestLocation(point),
    );

    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: pageAppBar(dark, title: 'Developer'),
      extendBodyBehindAppBar: true,
      body: ListView(
        padding: pagePadding(context),
        children: [
          ReadableWidth(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SettingsHeader(title: 'Test location', darkMode: dark),
                SettingsCard(
                  darkMode: dark,
                  child: Column(
                    children: [
                      ListTile(
                        title: Text(
                          test == null
                              ? 'Using the GPS'
                              : 'Using a test location',
                          style: style,
                        ),
                        subtitle: test == null
                            ? null
                            : Text(_format(test), style: style),
                        trailing: test == null
                            ? null
                            : TextButton(
                                onPressed: () => dev.setTestLocation(null),
                                child: const Text('Use GPS'),
                              ),
                      ),
                      if (centre != null) place("The map's centre", centre),
                      for (final entry in places.entries)
                        place(entry.key, entry.value),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                SettingsHeader(title: 'Loaded within 5 km', darkMode: dark),
                SettingsCard(
                  darkMode: dark,
                  child: Column(
                    children: [
                      _row('User flags shown', counts.userFlags, style),
                      _row(
                        'Older flags hidden (Settings)',
                        map.hiddenOldFlags,
                        style,
                      ),
                      _row('Predictions shown now', counts.current, style),
                      _row(
                        'Predictions for other times of day',
                        counts.otherTimes,
                        style,
                      ),
                      _row('Expired predictions', counts.expired, style),
                      _row(
                        'Old-format AI documents (hidden)',
                        counts.oldFormat,
                        style,
                      ),
                      _row('Possible hazards', map.hazards.length, style),
                    ],
                  ),
                ),
                if (map.hazardProblems.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.md,
                      AppSpacing.md,
                      AppSpacing.md,
                      0,
                    ),
                    child: Text(
                      'Possible hazards: could not read '
                      '${map.hazardProblems.map(_partName).join(', ')}. '
                      'They are tried again after moving 1 km or choosing '
                      'another test location.',
                      style: style,
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  child: Text(_explanation(counts), style: style),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _row(String label, int count, TextStyle style) => ListTile(
    title: Text(label, style: style),
    trailing: Text('$count', style: style),
  );

  static String _partName(HazardPart part) => switch (part) {
    HazardPart.safety => 'police, clinics and cameras',
    HazardPart.roads => 'main roads and junctions (OpenStreetMap)',
    HazardPart.areas => 'water, forests and parks (OpenStreetMap)',
    HazardPart.elevation => 'elevations (Open-Meteo)',
  };

  static String _explanation(PredictionDiagnostics counts) {
    final newest = counts.newestFlag;
    final age = newest == null
        ? ''
        : ' The newest flag here is ${DateTime.now().difference(newest).inDays} days old.';
    if (counts.predictions == 0) {
      return 'No predictions within 5 km. The prediction server '
          'only predicts where 2 or more flags from the past year fall in '
          'the same square of about 550 m, and its predictions expire after '
          '25 hours, so it has to run every day (make predict in server/).'
          '$age';
    }
    if (counts.current == 0) {
      return 'Predictions exist here, but none is for this time of day or '
          'still current.$age';
    }
    return 'The map shows ${counts.current} predictions here.$age';
  }
}
