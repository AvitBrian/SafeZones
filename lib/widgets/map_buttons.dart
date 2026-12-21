import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_icons.dart';
import '../theme/app_spacing.dart';
import 'glass.dart';

class MapButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final bool dark;
  final bool selected;

  /// Lets the screen show the tooltip without a hover.
  final GlobalKey<TooltipState>? tooltipKey;

  const MapButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    required this.dark,
    this.selected = false,
    this.tooltipKey,
  });

  @override
  Widget build(BuildContext context) => Glass(
    dark: dark,
    oval: true,
    child: Tooltip(
      key: tooltipKey,
      message: tooltip,
      child: IconButton(
        iconSize: AppSizes.icon,
        constraints: const BoxConstraints.tightFor(
          width: AppSizes.minTapTarget,
          height: AppSizes.minTapTarget,
        ),
        color: selected
            ? AppColors.glassAccent(dark)
            : AppColors.glassText(dark),
        icon: Icon(icon),
        onPressed: onPressed,
      ),
    ),
  );
}

class PredictionsButton extends StatelessWidget {
  static const String label = 'Show AI predictions near me';

  final bool predictionsShown;
  final VoidCallback onPressed;
  final bool dark;

  const PredictionsButton({
    super.key,
    required this.predictionsShown,
    required this.onPressed,
    required this.dark,
  });

  @override
  Widget build(BuildContext context) => MapButton(
    icon: predictionsShown ? AppIcons.predictionsFill : AppIcons.predictions,
    tooltip: label,
    onPressed: onPressed,
    dark: dark,
    selected: predictionsShown,
  );
}

class RecenterButton extends StatelessWidget {
  static const String label = 'Go to my location';

  final VoidCallback onPressed;
  final bool dark;

  const RecenterButton({
    super.key,
    required this.onPressed,
    required this.dark,
  });

  @override
  Widget build(BuildContext context) => MapButton(
    icon: AppIcons.myLocation,
    tooltip: label,
    onPressed: onPressed,
    dark: dark,
  );
}
