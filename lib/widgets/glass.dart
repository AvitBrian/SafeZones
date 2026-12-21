import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// Frosted glass. The shader can't read Google Maps' native view, so the
/// frosted mode is used everywhere to look the same on both maps.
class Glass extends StatelessWidget {
  final bool dark;
  final BorderRadius radius;
  final EdgeInsetsGeometry padding;
  final Widget child;

  final Color? tint;

  final bool oval;

  const Glass({
    super.key,
    required this.dark,
    required this.child,
    this.radius = AppRadius.panel,
    this.padding = EdgeInsets.zero,
    this.tint,
    this.oval = false,
  });

  @override
  Widget build(BuildContext context) {
    if (kIsWeb) {
      // Browsers redraw the blur on every frame the map moves, which made the
      // website lag, so it gets a plain see-through surface instead.
      final fill = tint ?? AppColors.glass(dark);
      const shadow = [
        BoxShadow(
          color: Color(0x33000000),
          blurRadius: 8,
          offset: Offset(0, 2),
        ),
      ];
      return Container(
        padding: padding,
        clipBehavior: Clip.antiAlias,
        decoration: oval
            ? BoxDecoration(
                shape: BoxShape.circle,
                color: fill,
                boxShadow: shadow,
              )
            : BoxDecoration(
                borderRadius: radius,
                color: fill,
                boxShadow: shadow,
              ),
        child: Material(type: MaterialType.transparency, child: child),
      );
    }
    return GlassContainer(
      shape: oval
          ? const LiquidOval()
          : LiquidRoundedSuperellipse(borderRadius: radius.topLeft.x),
      platformViewBackdrop: true,
      settings: LiquidGlassSettings(
        glassColor: tint ?? AppColors.liquidTint(dark),
        blur: 10,
        thickness: 22,
        lightIntensity: 0.6,
        saturation: 1.4,
      ),
      padding: padding,
      // So ink ripples and text styles work on it.
      child: Material(type: MaterialType.transparency, child: child),
    );
  }
}

class SheetGrabber extends StatelessWidget {
  final bool dark;

  const SheetGrabber({super.key, required this.dark});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: AppSpacing.sm),
    child: Center(
      child: Container(
        width: 36,
        height: 5,
        decoration: BoxDecoration(
          color: AppColors.glassMuted(dark).withValues(alpha: 0.5),
          borderRadius: BorderRadius.circular(2.5),
        ),
      ),
    ),
  );
}
