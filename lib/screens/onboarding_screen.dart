import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../theme/app_icons.dart';

/// Shown once before the first sign-in and again from Settings.
class OnboardingScreen extends StatefulWidget {
  /// Called after the screen is marked seen.
  final VoidCallback onFinished;

  final String finishLabel;

  const OnboardingScreen({
    super.key,
    required this.onFinished,
    this.finishLabel = 'Get started',
  });

  static const String seenKey = 'onboarding_seen';

  static Future<bool> seen() async =>
      (await SharedPreferences.getInstance()).getBool(seenKey) ?? false;

  static Future<void> markSeen() async =>
      (await SharedPreferences.getInstance()).setBool(seenKey, true);

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

/// Also the rows of the website's landing page, which show [example]
/// without the box behind it.
class OnboardingStep {
  final String title;
  final String body;
  final Widget example;
  const OnboardingStep(this.title, this.body, this.example);
}

const _muted = TextStyle(color: AppColors.onPrimaryMuted);

final onboardingSteps = <OnboardingStep>[
  const OnboardingStep(
    'See danger before you reach it',
    'SafeZones shows what people around you have reported, and warns you '
        'when you come close to a place that isn\'t safe.',
    WarningExample(),
  ),
  OnboardingStep(
    'Flag what you see',
    'Long-press the map within 1 km of you and choose what happened. '
        'Everyone nearby sees your flag. Tap one of your own flags to remove it.',
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'What did you see?',
          style: AppTextStyles.label.copyWith(color: AppColors.onPrimary),
        ),
        const SizedBox(height: AppSpacing.md),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            for (final (tag, asset) in const [
              ('Theft', 'theft'),
              ('Assault', 'assault'),
              ('Accident', 'accident'),
              ('Natural hazard', 'hazard'),
              ('Other', 'other'),
            ])
              _pill(_avatar(asset, 24), tag),
          ],
        ),
      ],
    ),
  ),
  OnboardingStep(
    'Predictions fill in the gaps',
    'Where a place has been flagged more than once, SafeZones predicts what '
        'is likely there at each time of day. Agree or disagree to make it '
        'better.',
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _avatar('prediction', AppSizes.cardPicture),
            const SizedBox(width: AppSpacing.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Predicted danger',
                    style: AppTextStyles.title.copyWith(
                      color: AppColors.onPrimary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    '62% likely tonight, most often theft',
                    style: AppTextStyles.bodySmall.merge(_muted),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        Wrap(
          spacing: AppSpacing.sm,
          runSpacing: AppSpacing.sm,
          children: [
            _pill(
              const Icon(
                AppIcons.thumbsUp,
                size: AppSizes.iconSmall,
                color: AppColors.successOnDark,
              ),
              'Agree',
            ),
            _pill(
              const Icon(
                AppIcons.thumbsDown,
                size: AppSizes.iconSmall,
                color: AppColors.dangerOnDark,
              ),
              'Disagree',
            ),
          ],
        ),
      ],
    ),
  ),
  OnboardingStep(
    'Help is two taps away',
    'The red SOS button calls your emergency contact, sends them your '
        'location on WhatsApp, or calls 112. Set the contact in Settings '
        'before you need it.',
    Row(
      children: [
        Container(
          width: 60,
          height: 60,
          alignment: Alignment.center,
          decoration: const BoxDecoration(
            color: AppColors.danger,
            shape: BoxShape.circle,
          ),
          child: Text(
            'SOS',
            style: AppTextStyles.label.copyWith(
              color: AppColors.onPrimary,
              fontWeight: FontWeight.w800,
            ),
          ),
        ),
        const SizedBox(width: AppSpacing.md),
        Expanded(
          child: Text(
            'Tap it, then choose how to reach help.',
            style: AppTextStyles.body.copyWith(color: AppColors.onPrimary),
          ),
        ),
      ],
    ),
  ),
];

/// The warning the app shows near a reported place, as an example.
class WarningExample extends StatelessWidget {
  /// Drawn on a dark page; false on a light one.
  final bool dark;
  final TextStyle titleStyle;

  const WarningExample({
    super.key,
    this.dark = true,
    this.titleStyle = AppTextStyles.title,
  });

  @override
  Widget build(BuildContext context) => Row(
    children: [
      _avatar('theft_near', AppSizes.cardPicture),
      const SizedBox(width: AppSpacing.md),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Theft reported nearby',
              style: titleStyle.copyWith(color: AppColors.heading(dark)),
            ),
            const SizedBox(height: AppSpacing.xs),
            Text(
              '120 m away, near Nyabugogo bus park\nPlaced 3 days ago at 21:40',
              style: AppTextStyles.bodySmall.copyWith(
                color: AppColors.subtext(dark),
              ),
            ),
          ],
        ),
      ),
    ],
  );
}

Widget _avatar(String name, double size) =>
    Image.asset('assets/avatars/$name.png', width: size, height: size);

Widget _pill(Widget icon, String label) => Container(
  padding: const EdgeInsets.symmetric(
    horizontal: AppSpacing.md - 4,
    vertical: AppSpacing.xs + 2,
  ),
  decoration: BoxDecoration(
    color: Colors.white.withValues(alpha: 0.08),
    borderRadius: AppRadius.small,
  ),
  child: Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      icon,
      const SizedBox(width: AppSpacing.sm),
      Flexible(
        child: Text(
          label,
          style: AppTextStyles.bodySmall.copyWith(color: AppColors.onPrimary),
        ),
      ),
    ],
  ),
);

/// Hidden from screen readers: the page text already says the same.
Widget _example(Widget child) => ExcludeSemantics(
  child: Container(
    width: double.infinity,
    padding: const EdgeInsets.all(AppSpacing.md),
    decoration: const BoxDecoration(
      color: AppColors.chromeRaised,
      borderRadius: AppRadius.panel,
    ),
    child: child,
  ),
);

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _pages = PageController();
  int _index = 0;

  bool get _last => _index == onboardingSteps.length - 1;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    await OnboardingScreen.markSeen();
    widget.onFinished();
  }

  void _next() {
    if (_last) {
      _finish();
    } else if (MediaQuery.disableAnimationsOf(context)) {
      _pages.jumpToPage(_index + 1);
    } else {
      _pages.nextPage(duration: AppMotion.medium, curve: Curves.easeOutCubic);
    }
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AppColors.chrome,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppSizes.onboardingWidth,
              ),
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      AppSpacing.sm,
                      AppSpacing.sm,
                      0,
                    ),
                    child: Row(
                      children: [
                        Text(
                          '${_index + 1} of ${onboardingSteps.length}',
                          style: AppTextStyles.label.copyWith(
                            color: AppColors.linkOnDark,
                          ),
                        ),
                        const Spacer(),
                        Visibility(
                          visible: !_last,
                          maintainSize: true,
                          maintainAnimation: true,
                          maintainState: true,
                          child: TextButton(
                            onPressed: _finish,
                            child: const Text('Skip', style: _muted),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: PageView.builder(
                      controller: _pages,
                      itemCount: onboardingSteps.length,
                      onPageChanged: (i) => setState(() => _index = i),
                      itemBuilder: (context, i) => SingleChildScrollView(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.lg,
                          AppSpacing.xl,
                          AppSpacing.lg,
                          AppSpacing.lg,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Semantics(
                              header: true,
                              child: Text(
                                onboardingSteps[i].title,
                                style: AppTextStyles.display.copyWith(
                                  color: AppColors.onPrimary,
                                ),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            Text(
                              onboardingSteps[i].body,
                              style: AppTextStyles.body.merge(_muted),
                            ),
                            const SizedBox(height: AppSpacing.xl),
                            _example(onboardingSteps[i].example),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.lg,
                      0,
                      AppSpacing.lg,
                      AppSpacing.md,
                    ),
                    child: Row(
                      children: [
                        ExcludeSemantics(
                          child: Row(
                            children: [
                              for (var i = 0; i < onboardingSteps.length; i++)
                                AnimatedContainer(
                                  duration: still
                                      ? Duration.zero
                                      : AppMotion.medium,
                                  margin: const EdgeInsets.only(
                                    right: AppSpacing.sm,
                                  ),
                                  width: i == _index
                                      ? AppSpacing.xl
                                      : AppSpacing.sm,
                                  height: AppSpacing.sm,
                                  decoration: BoxDecoration(
                                    color: i == _index
                                        ? AppColors.linkOnDark
                                        : Colors.white24,
                                    borderRadius: AppRadius.tag,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        // Expanded so a long label wraps at large text sizes.
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: FilledButton(
                              onPressed: _next,
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.buttonFill(true),
                                foregroundColor: AppColors.onButton(true),
                                minimumSize: const Size(120, 52),
                                shape: const RoundedRectangleBorder(
                                  borderRadius: AppRadius.card,
                                ),
                              ),
                              child: Text(
                                _last ? widget.finishLabel : 'Next',
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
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
