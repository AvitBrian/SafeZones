import 'dart:async';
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
import '../providers/settings_provider.dart';
import '../services/auth_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_icons.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../theme/app_theme.dart';
import '../utils/distance_text.dart';
import '../utils/next_screen.dart';
import '../utils/wide_layout.dart';
import '../widgets/auth/account_pending.dart';
import '../widgets/auth/auth_form_widgets.dart';
import '../widgets/auth/auth_widgets.dart';
import '../widgets/map_surface.dart';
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
/// it turns slowly round the visitor's last known position, or Kigali.
class LandingScreen extends StatefulWidget {
  static const LatLng kigali = LatLng(-1.9441, 30.0619);

  /// Never asks for the location: only a position saved after an earlier
  /// sign-in counts.
  static LatLng centre(SettingsProvider settings) =>
      settings.lastPosition ?? kigali;

  /// Shown over the map at the bottom of the screen, where the
  /// OpenStreetMap tile licence asks for it.
  final Widget? attribution;

  /// The card rises in once the map under it has drawn.
  final bool mapReady;

  const LandingScreen({super.key, this.attribution, required this.mapReady});

  /// Fits the narrowest wide window, a screen edge in from each side.
  static const double _cardWidth =
      AppSizes.wideLayoutWidth - 2 * AppSpacing.screenEdge;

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

  /// The card shows without the map if the map hasn't drawn by then, as
  /// when a browser blocks Google's script, so people can still sign in.
  late final Timer _mapWait;
  bool _waited = false;

  void _turnMap() => context.read<MapProvider>().orbit(
    LandingScreen.centre(context.read<SettingsProvider>()),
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
  void initState() {
    super.initState();
    _mapWait = Timer(
      const Duration(seconds: 3),
      () => setState(() => _waited = true),
    );
  }

  @override
  void dispose() {
    _mapWait.cancel();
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

  void _showHowItWorks() => Scrollable.ensureVisible(
    _how.currentContext!,
    duration: AppMotion.long,
    curve: Curves.easeInOut,
  );

  Widget _howLink() => TextButton(
    onPressed: _showHowItWorks,
    style: TextButton.styleFrom(padding: EdgeInsets.zero),
    child: const Text('How it works'),
  );

  /// What SafeZones is, with the warning it shows as an example.
  Widget _story(bool wide) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Image.asset(
        'assets/images/logo_light.png',
        height: AppSizes.icon,
        semanticLabel: 'SafeZones',
      ),
      SizedBox(height: wide ? AppSpacing.xxl : AppSpacing.xl),
      Semantics(
        header: true,
        child: Text(
          'See danger before you reach it',
          style: (wide ? AppTextStyles.hero : AppTextStyles.display).copyWith(
            color: AppColors.heading(false),
          ),
        ),
      ),
      const SizedBox(height: AppSpacing.md),
      Text(
        'SafeZones shows what people around you in Kigali have reported, '
        'predicts where danger is likely at each time of day, and warns you '
        'when you come close to a place that isn\'t safe.',
        style: AppTextStyles.body.copyWith(color: AppColors.subtext(false)),
      ),
      const SizedBox(height: AppSpacing.xl),
      // The text beside it already says what it shows.
      ExcludeSemantics(
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: const BoxDecoration(
            color: AppColors.surfaceLight,
            borderRadius: AppRadius.card,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            spacing: AppSpacing.xs,
            children: [
              const WarningExample(
                dark: false,
                titleStyle: AppTextStyles.label,
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
                decoration: BoxDecoration(
                  color: AppColors.backgroundLight,
                  border: Border.all(color: AppColors.divider(false)),
                  borderRadius: AppRadius.tag,
                ),
                child: Text(
                  'Example',
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.subtext(false),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      if (wide) ...[
        const Spacer(),
        const SizedBox(height: AppSpacing.xl),
        _howLink(),
      ],
    ],
  );

  Widget _signIn(bool wide) {
    final auth = context.watch<AuthService>();
    final signIn = auth.showSignIn;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (auth.isSignedIn)
          const AccountPending()
        else ...[
          AuthGreeting(
            title: signIn ? 'Sign in to open the map' : 'Create your account',
            // A heading, without the letter spacing of the text around it.
            titleStyle: AppTextStyles.label.copyWith(letterSpacing: 0),
            lines: [
              signIn
                  ? 'Use the same account as the SafeZones app.'
                  : 'Use it on the website and in the SafeZones app.',
            ],
            lineStyle: AppTextStyles.bodySmall,
          ),
          const SizedBox(height: AppSpacing.lg),
          signIn ? const SignInForm() : const SignUpForm(),
          const SizedBox(height: AppSpacing.sm),
          const AuthSwitch(),
        ],
        if (!wide) Center(child: _howLink()),
      ],
    );
  }

  /// One light card over the map: the story beside the sign-in form, or
  /// above it on a narrow screen.
  Widget _card(bool wide) {
    final padding = EdgeInsets.all(wide ? AppSpacing.xxl : AppSpacing.xl);
    final story = Padding(padding: padding, child: _story(wide));
    final form = Padding(padding: padding, child: _signIn(wide));
    final line = AppColors.divider(false);
    return Theme(
      data: AppTheme.light(),
      child: MapSurface(
        color: AppColors.backgroundLight,
        child: wide
            ? IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: story),
                    VerticalDivider(width: 1, color: line),
                    Expanded(child: form),
                  ],
                ),
              )
            : Column(
                children: [
                  story,
                  Divider(height: 1, color: line),
                  form,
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
        if (widget.attribution != null)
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
    final rise = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : AppMotion.long;
    final shown = widget.mapReady || _waited;
    final card = AnimatedOpacity(
      opacity: shown ? 1 : 0,
      duration: rise,
      curve: Curves.easeOut,
      child: AnimatedContainer(
        duration: rise,
        curve: Curves.easeOutCubic,
        transform: Matrix4.translationValues(
          0,
          shown ? 0 : 3 * AppSpacing.xxl,
          0,
        ),
        child: IgnorePointer(ignoring: !shown, child: _card(wide)),
      ),
    );
    return Theme(
      data: AppTheme.chrome(Theme.of(context)),
      child: Stack(
        children: [
          Positioned.fill(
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
                      ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: viewport.maxHeight,
                        ),
                        // The first view keeps clear of Google's logo and
                        // terms; once scrolled, the sheet covers the map.
                        child: Padding(
                          padding: const EdgeInsets.only(
                            bottom: AppSpacing.xxl,
                          ),
                          child: Align(
                            alignment: wide
                                ? Alignment.center
                                : Alignment.topCenter,
                            child: Padding(
                              padding: const EdgeInsets.all(
                                AppSpacing.screenEdge,
                              ),
                              child: SizedBox(
                                width: wide ? LandingScreen._cardWidth : null,
                                child: card,
                              ),
                            ),
                          ),
                        ),
                      ),
                      Material(
                        color: AppColors.chrome,
                        elevation: 8,
                        shape: const RoundedRectangleBorder(
                          borderRadius: AppRadius.sheet,
                        ),
                        child: Padding(
                          padding: margin.copyWith(
                            top: section,
                            bottom: section,
                          ),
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
                                'The predictions are a research prototype, '
                                'not a safety guarantee.',
                              ),
                              _row(wide, _safePlaces),
                              _row(wide, steps[3]),
                              _footer(wide),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          if (widget.attribution case final attribution?)
            Positioned(right: 0, bottom: 0, child: attribution),
        ],
      ),
    );
  }
}
