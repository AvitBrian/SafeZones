import 'dart:math' as math;

import 'package:latlong2/latlong.dart' show LatLng;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../Components/terms_sheet.dart';
import '../models/hazard.dart';
import '../pages/privacy_policy_page.dart';
import '../pages/sign_in.dart';
import '../pages/sign_up.dart';
import '../providers/map_provider.dart';
import '../services/auth_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_icons.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../theme/app_theme.dart';
import '../utils/distance_text.dart';
import '../utils/next_screen.dart';
import '../utils/wide_layout.dart';
import '../widgets/auth/auth_form_widgets.dart';
import '../widgets/auth/auth_widgets.dart';
import '../widgets/osm_attribution.dart';
import '../widgets/safe_places_sheet.dart' show safePlaceLabel;
import 'onboarding_screen.dart';

const _muted = TextStyle(color: AppColors.onPrimaryMuted);

final _safePlaces = OnboardingStep(
  'Know where to go for help',
  'Safe places lists the police stations and hospitals within 5 km, nearest '
      'first. Choose one to get a walking route there.',
  Column(
    children: [
      for (final (kind, name, metres) in const [
        (HazardKind.health, 'Best Care Specialists Hospital', 1100.0),
        (HazardKind.police, 'Kimironko Police Station', 1500.0),
      ])
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Image.asset(
            kind.asset,
            width: AppSizes.iconLarge,
            height: AppSizes.iconLarge,
          ),
          title: Text(
            name,
            style: AppTextStyles.label.copyWith(color: AppColors.onPrimary),
          ),
          subtitle: Text(
            '${distanceText(metres)} · ${safePlaceLabel(kind)}',
            style: AppTextStyles.bodySmall.merge(_muted),
          ),
          trailing: const Icon(AppIcons.walk, color: AppColors.linkOnDark),
        ),
    ],
  ),
);

/// The website's page for signed-out visitors, laid over the live map while
/// it turns slowly round Kigali.
class LandingScreen extends StatefulWidget {
  static const LatLng kigali = LatLng(-1.9441, 30.0619);

  /// Shown over the map at the bottom of the first view, where the
  /// OpenStreetMap tile licence asks for it.
  final Widget? attribution;

  const LandingScreen({super.key, this.attribution});

  @override
  State<LandingScreen> createState() => _LandingScreenState();
}

class _LandingScreenState extends State<LandingScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _orbit = AnimationController(
    vsync: this,
    duration: const Duration(minutes: 2),
  )..addListener(_turnMap);
  late final _scroll = ScrollController()..addListener(_updateOrbit);
  final _how = GlobalKey();
  bool _still = false;

  void _turnMap() => context.read<MapProvider>().orbit(
    LandingScreen.kigali,
    360 * _orbit.value,
  );

  void _updateOrbit() {
    // Once the first view has scrolled away, the page hides the whole map.
    final hidden =
        _scroll.hasClients &&
        _scroll.offset > _scroll.position.viewportDimension;
    if (_still || hidden) {
      _orbit.stop();
    } else if (!_orbit.isAnimating) {
      _orbit.repeat();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _still = MediaQuery.disableAnimationsOf(context);
    if (_still) _turnMap();
    _updateOrbit();
  }

  @override
  void dispose() {
    _orbit.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// Side by side on a wide screen, one above the other otherwise.
  Widget _pair(bool wide, Widget first, Widget second) => wide
      ? Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          spacing: AppSpacing.xxl,
          children: [
            for (final child in [first, second])
              Flexible(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: AppSizes.authCardWidth,
                  ),
                  child: child,
                ),
              ),
          ],
        )
      : Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: AppSpacing.xl,
          children: [first, second],
        );

  Widget _panel(bool wide) {
    final signIn = context.watch<AuthService>().showSignIn;
    return Material(
      color: AppColors.chrome,
      borderRadius: AppRadius.panel,
      child: Padding(
        padding: EdgeInsets.all(wide ? AppSpacing.xxl : AppSpacing.xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            AuthGreeting(
              title: signIn ? 'Sign in to open the map' : 'Create your account',
              titleStyle: AppTextStyles.title,
              lines: [
                signIn
                    ? 'Use the same account as the SafeZones app.'
                    : 'Use it on the website and in the SafeZones app.',
              ],
              lineStyle: AppTextStyles.bodySmall,
            ),
            const SizedBox(height: AppSpacing.xl),
            signIn ? const SignInForm() : const SignUpForm(),
            const SizedBox(height: AppSpacing.md),
            const AuthSwitch(),
          ],
        ),
      ),
    );
  }

  Widget _row(bool wide, OnboardingStep step, [String? note]) => _pair(
    wide,
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.md,
      children: [
        Semantics(
          header: true,
          child: Text(
            step.title,
            style: AppTextStyles.title.copyWith(color: AppColors.onPrimary),
          ),
        ),
        Text(step.body, style: AppTextStyles.body.merge(_muted)),
        if (note != null)
          Text(note, style: AppTextStyles.bodySmall.merge(_muted)),
      ],
    ),
    // The text beside it already says the same.
    ExcludeSemantics(child: step.example),
  );

  Widget _footer(bool wide) {
    final brand = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Image.asset('assets/images/mark_dark.png', height: AppSizes.iconLarge),
        const SizedBox(width: AppSpacing.md),
        Flexible(
          child: Text(
            'Built by Avit Brian Mugisha. All rights reserved.',
            style: AppTextStyles.bodySmall.merge(_muted),
          ),
        ),
      ],
    );
    final links = Column(
      crossAxisAlignment: wide
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        Wrap(
          children: [
            TextButton(
              onPressed: () => nextScreen(context, const PrivacyPolicyPage()),
              child: const Text('Privacy policy'),
            ),
            TextButton(
              onPressed: () => TermsSheet.show(context),
              child: const Text('Terms & Conditions'),
            ),
          ],
        ),
        Text(
          'Map data ${OsmAttribution.text}',
          style: AppTextStyles.bodySmall.merge(_muted),
        ),
      ],
    );
    return wide
        ? Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Flexible(child: brand),
              links,
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSpacing.xl,
            children: [brand, links],
          );
  }

  @override
  Widget build(BuildContext context) {
    final wide = wideLayout(MediaQuery.sizeOf(context));
    final section = wide ? 2 * AppSpacing.xxl : AppSpacing.xxl;
    final steps = onboardingSteps;
    return Theme(
      data: AppTheme.chrome(Theme.of(context)),
      child: LayoutBuilder(
        builder: (context, viewport) {
          final margin = EdgeInsets.symmetric(
            horizontal: math.max(
              AppSpacing.page,
              (viewport.maxWidth - AppSizes.landingWidth) / 2,
            ),
          );
          return SingleChildScrollView(
            controller: _scroll,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  constraints: BoxConstraints(
                    minHeight: viewport.maxHeight - AppSizes.minTapTarget,
                  ),
                  color: AppColors.mapScrim,
                  padding: margin.copyWith(bottom: section),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: AppSpacing.xl,
                        ),
                        child: Row(
                          children: [
                            Image.asset(
                              'assets/images/logo_dark.png',
                              height: AppSizes.iconLarge,
                              semanticLabel: 'SafeZones',
                            ),
                            const Spacer(),
                            TextButton(
                              onPressed: () => Scrollable.ensureVisible(
                                _how.currentContext!,
                                duration: AppMotion.long,
                              ),
                              child: const Text('How it works'),
                            ),
                          ],
                        ),
                      ),
                      _pair(
                        wide,
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: wide ? AppSpacing.xl : AppSpacing.md,
                          children: [
                            Semantics(
                              header: true,
                              child: Text(
                                'See danger before you reach it',
                                style:
                                    (wide
                                            ? AppTextStyles.hero
                                            : AppTextStyles.display)
                                        .copyWith(color: AppColors.onPrimary),
                              ),
                            ),
                            Text(
                              'SafeZones shows what people around you in '
                              'Kigali have reported, predicts where danger '
                              'is likely at each time of day, and warns you '
                              'when you come close to a place that isn\'t '
                              'safe.',
                              style: AppTextStyles.body.copyWith(
                                color: AppColors.onPrimary,
                              ),
                            ),
                          ],
                        ),
                        _panel(wide),
                      ),
                      const SizedBox.shrink(),
                    ],
                  ),
                ),
                // Unscrimmed, so Google's logo and terms stay readable.
                SizedBox(
                  height: AppSizes.minTapTarget,
                  child: Align(
                    alignment: Alignment.bottomRight,
                    child: widget.attribution,
                  ),
                ),
                Container(
                  color: AppColors.chrome,
                  padding: margin.copyWith(top: section, bottom: section),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: section,
                    children: [
                      Semantics(
                        header: true,
                        child: Text(
                          'How it works',
                          key: _how,
                          style: AppTextStyles.display.copyWith(
                            color: AppColors.onPrimary,
                          ),
                        ),
                      ),
                      _row(
                        wide,
                        OnboardingStep(
                          'Get warned before you get close',
                          steps[0].body,
                          steps[0].example,
                        ),
                      ),
                      _row(wide, steps[1]),
                      _row(
                        wide,
                        steps[2],
                        'The predictions are a research prototype, not a '
                        'safety guarantee.',
                      ),
                      _row(wide, _safePlaces),
                      _row(wide, steps[3]),
                      _footer(wide),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
