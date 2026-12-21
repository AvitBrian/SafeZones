import 'package:material_ui/material_ui.dart';

import '../Components/button.dart';
import '../services/location_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../theme/app_icons.dart';

/// Checks again when the app resumes, e.g. back from the phone's Settings.
class LocationUnavailable extends StatefulWidget {
  final LocationProblem problem;
  final Color backgroundColor;

  final VoidCallback onRetry;

  final VoidCallback onTurnOnTracking;

  const LocationUnavailable({
    super.key,
    required this.problem,
    required this.backgroundColor,
    required this.onRetry,
    required this.onTurnOnTracking,
  });

  @override
  State<LocationUnavailable> createState() => _LocationUnavailableState();
}

class _LocationUnavailableState extends State<LocationUnavailable>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) widget.onRetry();
  }

  Future<void> _fix() async {
    switch (widget.problem) {
      case LocationProblem.servicesOff:
      case LocationProblem.deniedForever:
        // Re-checked when the app resumes.
        final opened = await LocationService.openSettingsFor(widget.problem);
        if (!opened) widget.onRetry();
      case LocationProblem.trackingOff:
        widget.onTurnOnTracking();
      case LocationProblem.denied:
      case LocationProblem.noFix:
        widget.onRetry();
    }
  }

  @override
  Widget build(BuildContext context) {
    final copy = _LocationCopy.of(widget.problem);
    final textColor = AppColors.onColor(widget.backgroundColor);
    final dark = textColor == Colors.white;
    return Scaffold(
      backgroundColor: widget.backgroundColor,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: AppSizes.wideCard),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    copy.icon,
                    size: AppSizes.iconLarge * 2,
                    color: AppColors.accent(dark),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Semantics(
                    header: true,
                    child: Text(
                      copy.title,
                      textAlign: TextAlign.center,
                      style: AppTextStyles.title.copyWith(color: textColor),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    copy.body,
                    textAlign: TextAlign.center,
                    style: AppTextStyles.body.copyWith(
                      color: AppColors.subtext(dark),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xl),
                  MyButton(
                    label: copy.action,
                    onTap: _fix,
                    width: double.infinity,
                    height: 52,
                    roundness: AppRadius.card,
                    backgroundColor: AppColors.buttonFill(dark),
                    color: AppColors.onButton(dark),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LocationCopy {
  final IconData icon;
  final String title;
  final String body;
  final String action;

  const _LocationCopy(this.icon, this.title, this.body, this.action);

  static _LocationCopy of(LocationProblem problem) => switch (problem) {
    LocationProblem.servicesOff => const _LocationCopy(
      AppIcons.locationOff,
      'Location Services are off',
      'SafeZones needs your location to show dangers near you. Turn on '
          'Location Services, then come back to the app.',
      'Open Settings',
    ),
    LocationProblem.denied => const _LocationCopy(
      AppIcons.locationOff,
      'Allow location access',
      'SafeZones uses your location to show flagged zones and '
          'predicted dangers near you.',
      'Allow location',
    ),
    LocationProblem.deniedForever => const _LocationCopy(
      AppIcons.locationOff,
      'Location access is off',
      "Allow location for SafeZones in your phone's Settings, then "
          'come back to the app.',
      'Open Settings',
    ),
    LocationProblem.trackingOff => const _LocationCopy(
      AppIcons.locating,
      'Real-time tracking is off',
      "You turned off location tracking in SafeZones' settings. Turn "
          'it on to see dangers near you.',
      'Turn on tracking',
    ),
    LocationProblem.noFix => const _LocationCopy(
      AppIcons.locationFixed,
      "Can't find your location",
      'Location access is on, but no position arrived. Move somewhere '
          'with a GPS or network signal, then try again.',
      'Try again',
    ),
  };
}
