import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';
import 'package:provider/provider.dart';

import '../pages/settings_page.dart';
import '../providers/settings_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_icons.dart';
import '../theme/app_spacing.dart';
import '../utils/next_screen.dart';
import 'glass.dart';
import 'map_buttons.dart';

/// The app's badge: zooms the map in or out, and circles while map data
/// loads.
class LogoButton extends StatelessWidget {
  final bool busy;
  final VoidCallback? onPressed;
  final bool dark;

  /// Sits on its own glass circle, rather than on a bar.
  final bool onGlass;

  const LogoButton({
    super.key,
    required this.busy,
    required this.onPressed,
    required this.dark,
    this.onGlass = true,
  });

  @override
  Widget build(BuildContext context) {
    final button = IconButton(
      tooltip: 'Zoom in or out',
      icon: Image.asset(
        'assets/images/mark_${dark ? 'dark' : 'light'}.png',
        height: AppSizes.icon,
        semanticLabel: 'SafeZones',
      ),
      onPressed: onPressed,
    );
    return SizedBox.square(
      dimension: AppSizes.minTapTarget,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (onGlass)
            PointerInterceptor(
              intercepting: kIsWeb,
              child: Glass(dark: dark, oval: true, child: button),
            )
          else
            button,
          if (busy)
            CircularProgressIndicator(
              strokeWidth: 2,
              color: AppColors.glassAccent(dark),
              semanticsLabel: 'Loading map data',
            ),
        ],
      ),
    );
  }
}

/// The app's badge on the left and Settings on the right, floating over the
/// map like the other map buttons.
class TopBar extends StatelessWidget {
  final bool busy;
  final VoidCallback? onLogoTap;
  final Widget? center;

  const TopBar({super.key, this.busy = false, this.onLogoTap, this.center});

  /// Height below the status bar; the chips and notifications start after it.
  static const double contentHeight = AppSpacing.sm + AppSizes.minTapTarget;

  @override
  Widget build(BuildContext context) {
    final dark = context.watch<SettingsProvider>().darkMode;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.screenEdge,
        MediaQuery.paddingOf(context).top + AppSpacing.sm,
        AppSpacing.screenEdge,
        0,
      ),
      child: Row(
        children: [
          LogoButton(busy: busy, onPressed: onLogoTap, dark: dark),
          Expanded(child: Center(child: center)),
          MapButton(
            icon: AppIcons.settings,
            tooltip: 'Settings',
            dark: dark,
            onPressed: () => nextScreen(context, const SettingsPage()),
          ),
        ],
      ),
    );
  }
}
