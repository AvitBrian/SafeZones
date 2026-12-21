import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../providers/settings_provider.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import 'settings_section.dart';
import '../../theme/app_icons.dart';

class DarkModeTile extends StatefulWidget {
  const DarkModeTile({super.key});

  @override
  State<DarkModeTile> createState() => _DarkModeTileState();
}

class _DarkModeTileState extends State<DarkModeTile>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;
  late Animation<double> _rotationAnimation;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: AppMotion.long,
    );
    _rotationAnimation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeInOut),
    );

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final settings = Provider.of<SettingsProvider>(context, listen: false);
      if (settings.darkMode) {
        _animationController.value = 1.0;
      } else {
        _animationController.value = 0.0;
      }
    });
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  void _toggle(SettingsProvider settings) {
    if (settings.darkMode) {
      _animationController.reverse();
    } else {
      _animationController.forward();
    }
    settings.setDarkMode(!settings.darkMode);
  }

  @override
  Widget build(BuildContext context) {
    final settings = Provider.of<SettingsProvider>(context);
    return Semantics(
      toggled: settings.darkMode,
      child: InkWell(
        splashFactory: NoSplash.splashFactory,
        highlightColor: Colors.transparent,
        onTap: () => _toggle(settings),
        child: ListTile(
          title: Text("Dark mode", style: settingsTextStyle(settings.darkMode)),
          // The whole row toggles: a 24 px icon alone is too small a target.
          trailing: AnimatedBuilder(
            animation: _animationController,
            builder: (context, child) {
              return Transform.rotate(
                angle: _rotationAnimation.value * 2 * 3.14159,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Opacity(
                      opacity: 1 - _animationController.value,
                      child: const Icon(
                        AppIcons.sun,
                        color: AppColors.sunOnLight,
                        size: AppSizes.icon,
                      ),
                    ),
                    Opacity(
                      opacity: _animationController.value,
                      child: const Icon(
                        AppIcons.moon,
                        color: AppColors.linkOnDark,
                        size: AppSizes.icon,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
