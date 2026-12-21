import 'package:material_ui/material_ui.dart';

import '../models/hazard.dart';
import '../theme/app_icons.dart';
import '../theme/app_text_styles.dart';
import '../map/hazard_badges.dart';
import 'map_card.dart';

class HazardCard extends StatelessWidget {
  final Hazard hazard;

  /// e.g. "350 m away".
  final String distance;
  final VoidCallback? onSelected;

  final bool dark;

  const HazardCard({
    super.key,
    required this.hazard,
    required this.distance,
    this.onSelected,
    this.dark = false,
  });

  static String kindLabel(HazardKind kind) => switch (kind) {
    HazardKind.road => 'Possible crash spot',
    HazardKind.bus => 'Busy bus park',
    HazardKind.steep => 'Possible landslide or fall',
    HazardKind.water => 'Possible flooding or deep water',
    HazardKind.wild => 'Remote place',
    _ => 'Safety place',
  };

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label:
          '${hazard.title}. ${kindLabel(hazard.kind)}, $distance. '
          'Tap to see why',
      onTap: onSelected,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onSelected,
        child: MapCard(
          dark: dark,
          picture: MarkerImage(HazardBadges.asset(hazard.kind), size: 44),
          title: hazard.title,
          lines: [
            MapCard.line(
              '$distance, ${kindLabel(hazard.kind).toLowerCase()}',
              AppTextStyles.bodySmall,
              dark,
            ),
            MapCard.line(
              'Tap to see why',
              AppTextStyles.caption,
              dark,
              icon: AppIcons.info,
            ),
          ],
        ),
      ),
    );
  }
}
