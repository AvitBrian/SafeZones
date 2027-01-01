import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';

import '../theme/app_colors.dart';
import '../theme/app_icons.dart';
import '../theme/app_spacing.dart';
import 'glass.dart';
import 'map_surface.dart';

class MapButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final bool dark;
  final bool selected;

  /// The website's square button, solid like the cards beside it.
  final bool square;

  /// Fills the button, with a white icon.
  final Color? fill;

  const MapButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    required this.dark,
    this.selected = false,
    this.square = false,
    this.fill,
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
      color: fill != null
          ? AppColors.onPrimary
          : selected
          ? AppColors.glassAccent(dark)
          : AppColors.glassText(dark),
      icon: Icon(icon),
      onPressed: onPressed,
    );
    if (square) {
      return MapSurface(
        radius: AppRadius.card,
        color: fill ?? AppColors.chrome,
        child: button,
      );
    }
    return PointerInterceptor(
      intercepting: kIsWeb,
      child: Glass(dark: dark, oval: true, tint: fill, child: button),
    );
  }
}

class PredictionsButton extends StatelessWidget {
  static const String label = 'Show AI predictions near me';

  final bool predictionsShown;
  final VoidCallback onPressed;
  final bool dark;
  final bool square;

  const PredictionsButton({
    super.key,
    required this.predictionsShown,
    required this.onPressed,
    required this.dark,
    this.square = false,
  });

  @override
  Widget build(BuildContext context) => MapButton(
    icon: predictionsShown ? AppIcons.predictionsFill : AppIcons.predictions,
    tooltip: label,
    onPressed: onPressed,
    dark: dark,
    selected: predictionsShown,
    square: square,
  );
}

/// While a searched place is explored, it invites the user back: coloured,
/// with a ring that pulses out three times, until it is tapped.
class RecenterButton extends StatefulWidget {
  static const String label = 'Go to my location';

  final VoidCallback onPressed;
  final bool dark;
  final bool square;
  final bool invite;

  const RecenterButton({
    super.key,
    required this.onPressed,
    required this.dark,
    this.square = false,
    this.invite = false,
  });

  @override
  State<RecenterButton> createState() => _RecenterButtonState();
}

class _RecenterButtonState extends State<RecenterButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: AppMotion.long * 2,
  );
  bool _pulsed = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(RecenterButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    if (!widget.invite) {
      _pulsed = false;
      _pulse.reset();
    } else if (!_pulsed && !MediaQuery.disableAnimationsOf(context)) {
      _pulsed = true;
      _pulse.repeat(count: 3);
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const side = BorderSide(color: AppColors.primaryActive, width: 2);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        if (_pulsed)
          Positioned.fill(
            child: FadeTransition(
              opacity: ReverseAnimation(_pulse),
              child: ScaleTransition(
                scale: Tween(
                  begin: 1.0,
                  end: AppMotion.pulseScale,
                ).animate(_pulse),
                child: DecoratedBox(
                  decoration: ShapeDecoration(
                    shape: widget.square
                        ? const RoundedRectangleBorder(
                            borderRadius: AppRadius.card,
                            side: side,
                          )
                        : const CircleBorder(side: side),
                  ),
                ),
              ),
            ),
          ),
        MapButton(
          icon: AppIcons.myLocation,
          tooltip: RecenterButton.label,
          onPressed: widget.onPressed,
          dark: widget.dark,
          square: widget.square,
          fill: widget.invite ? AppColors.primaryActive : null,
        ),
      ],
    );
  }
}
