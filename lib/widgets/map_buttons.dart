import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';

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

  /// In a group of buttons that draws the background itself.
  final bool grouped;

  const MapButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    required this.dark,
    this.selected = false,
    this.grouped = false,
  });

  @override
  Widget build(BuildContext context) {
    final button = IconButton(
      tooltip: tooltip,
      iconSize: AppSizes.icon,
      constraints: const BoxConstraints.tightFor(
        width: AppSizes.minTapTarget,
        height: AppSizes.minTapTarget,
      ),
      color: selected ? AppColors.glassAccent(dark) : AppColors.glassText(dark),
      icon: Icon(icon),
      onPressed: onPressed,
    );
    if (grouped) return button;
    return PointerInterceptor(
      intercepting: kIsWeb,
      child: Glass(dark: dark, oval: true, child: button),
    );
  }
}

class PredictionsButton extends StatelessWidget {
  static const String label = 'Show AI predictions near me';

  final bool predictionsShown;
  final VoidCallback onPressed;
  final bool dark;
  final bool grouped;

  const PredictionsButton({
    super.key,
    required this.predictionsShown,
    required this.onPressed,
    required this.dark,
    this.grouped = false,
  });

  @override
  Widget build(BuildContext context) => MapButton(
    icon: predictionsShown ? AppIcons.predictionsFill : AppIcons.predictions,
    tooltip: label,
    onPressed: onPressed,
    dark: dark,
    selected: predictionsShown,
    grouped: grouped,
  );
}

class RecenterButton extends StatelessWidget {
  static const String label = 'Go to my location';

  final VoidCallback onPressed;
  final bool dark;
  final bool grouped;

  const RecenterButton({
    super.key,
    required this.onPressed,
    required this.dark,
    this.grouped = false,
  });

  @override
  Widget build(BuildContext context) => MapButton(
    icon: AppIcons.myLocation,
    tooltip: label,
    onPressed: onPressed,
    dark: dark,
    grouped: grouped,
  );
}
