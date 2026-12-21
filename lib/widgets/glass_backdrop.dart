import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../providers/settings_provider.dart';
import '../theme/app_colors.dart';

/// Soft colour behind every page, so the glass bars and cards have
/// something to catch the light from.
class GlassBackdrop extends StatelessWidget {
  final Widget child;

  const GlassBackdrop({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    final dark =
        context.watch<SettingsProvider?>()?.darkMode ??
        MediaQuery.platformBrightnessOf(context) == Brightness.dark;
    return Stack(
      children: [
        Positioned.fill(child: ColoredBox(color: AppColors.background(dark))),
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: RadialGradient(
                center: const Alignment(0, 1.4),
                radius: 1.1,
                colors: [
                  (dark ? const Color(0xFF4B43C9) : const Color(0xFFB9B4F7))
                      .withValues(alpha: dark ? 0.3 : 0.45),
                  AppColors.background(dark).withValues(alpha: 0),
                ],
              ),
            ),
          ),
        ),
        child,
      ],
    );
  }
}
