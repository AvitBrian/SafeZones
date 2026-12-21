import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../pages/settings_page.dart';
import '../providers/settings_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_icons.dart';
import '../theme/app_spacing.dart';
import '../utils/next_screen.dart';
import 'glass.dart';
import 'map_buttons.dart';

/// The app's badge on the left and Settings on the right, floating over the
/// map like the other map buttons.
class TopBar extends StatelessWidget {
  final bool busy;
  final VoidCallback? onLogoTap;
  final Widget? center;
  final Widget? leading;
  final Widget? trailing;

  const TopBar({
    super.key,
    this.busy = false,
    this.onLogoTap,
    this.center,
    this.leading,
    this.trailing,
  });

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
          SizedBox.square(
            dimension: AppSizes.minTapTarget,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Glass(
                  dark: dark,
                  oval: true,
                  child: IconButton(
                    tooltip: 'Zoom in or out',
                    icon: Image.asset(
                      'assets/images/mark_${dark ? 'dark' : 'light'}.png',
                      height: AppSizes.icon,
                      semanticLabel: 'SafeZones',
                    ),
                    onPressed: onLogoTap,
                  ),
                ),
                if (busy)
                  CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.glassAccent(dark),
                    semanticsLabel: 'Loading map data',
                  ),
              ],
            ),
          ),
          if (leading != null) ...[
            const SizedBox(width: AppSpacing.sm),
            leading!,
          ],
          Expanded(child: Center(child: center)),
          if (trailing != null) ...[
            trailing!,
            const SizedBox(width: AppSpacing.sm),
          ],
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
