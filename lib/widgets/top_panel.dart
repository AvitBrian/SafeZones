import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';
import 'package:provider/provider.dart';

import '../pages/settings_page.dart';
import '../providers/settings_provider.dart';
import '../theme/app_icons.dart';
import '../theme/app_spacing.dart';
import '../utils/next_screen.dart';
import 'glass.dart';
import 'map_buttons.dart';

/// The app's badge: zooms the map in or out.
class LogoButton extends StatelessWidget {
  final VoidCallback? onPressed;
  final bool dark;

  const LogoButton({super.key, required this.onPressed, required this.dark});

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
      child: PointerInterceptor(
        intercepting: kIsWeb,
        child: Glass(dark: dark, oval: true, child: button),
      ),
    );
  }
}

/// The app's badge on the left and Settings on the right, floating over the
/// map like the other map buttons.
class TopBar extends StatelessWidget {
  final VoidCallback? onLogoTap;
  final Widget? center;

  const TopBar({super.key, this.onLogoTap, this.center});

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
          LogoButton(onPressed: onLogoTap, dark: dark),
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
