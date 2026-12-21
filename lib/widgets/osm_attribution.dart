import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';

/// Links to the copyright page, as the OSM tile usage policy asks.
class OsmAttribution extends StatelessWidget {
  static const String text = '© OpenStreetMap contributors';
  static final Uri copyrightUrl = Uri.parse(
    'https://www.openstreetmap.org/copyright',
  );

  const OsmAttribution({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      link: true,
      label: '$text. Opens the OpenStreetMap copyright page',
      excludeSemantics: true,
      onTap: _open,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _open,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppSizes.minTapTarget),
          child: Align(
            alignment: Alignment.bottomLeft,
            widthFactor: 1,
            heightFactor: 1,
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: AppSpacing.xs / 2,
              ),
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.8),
                borderRadius: AppRadius.tag,
              ),
              child: Text(
                text,
                style: AppTextStyles.attribution.copyWith(
                  color: AppColors.text(false),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _open() => launchUrl(copyrightUrl, mode: LaunchMode.externalApplication);
}
