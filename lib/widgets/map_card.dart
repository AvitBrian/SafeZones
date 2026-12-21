import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import 'glass.dart';

/// Shared by alert and hazard cards so they keep the same height. Screen
/// readers hear the card as one button named [semanticLabel].
class MapCard extends StatelessWidget {
  final bool dark;
  final Widget picture;
  final String title;

  final List<Widget> lines;

  final bool glow;
  final String semanticLabel;
  final VoidCallback? onTap;

  const MapCard({
    super.key,
    required this.dark,
    required this.picture,
    required this.title,
    required this.lines,
    required this.semanticLabel,
    required this.onTap,
    this.glow = false,
  });

  static const double lineGap = 2;
  static const EdgeInsets padding = EdgeInsets.symmetric(
    horizontal: AppSpacing.md,
    vertical: AppSpacing.sm + AppSpacing.xs,
  );

  static Widget line(
    String text,
    TextStyle style,
    bool dark, {
    IconData? icon,
  }) => Row(
    children: [
      if (icon != null) ...[
        Icon(icon, size: AppSizes.iconSmall, color: AppColors.glassMuted(dark)),
        const SizedBox(width: AppSpacing.xs),
      ],
      Flexible(
        child: Text(
          text,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: style.copyWith(color: AppColors.glassMuted(dark)),
        ),
      ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: _Glow(
        on: glow,
        child: Glass(
          dark: dark,
          radius: AppRadius.card,
          tint: glow ? AppColors.danger.withValues(alpha: 0.12) : null,
          child: Semantics(
            button: true,
            label: semanticLabel,
            onTap: onTap,
            excludeSemantics: true,
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: padding,
                child: Row(
                  children: [
                    SizedBox.square(
                      dimension: AppSizes.cardPicture,
                      child: picture,
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.label.copyWith(
                              color: AppColors.glassText(dark),
                            ),
                          ),
                          for (final line in lines) ...[
                            const SizedBox(height: lineGap),
                            line,
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Glow extends StatefulWidget {
  final bool on;
  final Widget child;

  const _Glow({required this.on, required this.child});

  @override
  State<_Glow> createState() => _GlowState();
}

class _GlowState extends State<_Glow> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
    value: 1,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(_Glow old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    if (widget.on && !MediaQuery.disableAnimationsOf(context)) {
      if (!_pulse.isAnimating) _pulse.repeat(reverse: true);
    } else {
      _pulse.value = 1;
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.on) return widget.child;
    return AnimatedBuilder(
      animation: _pulse,
      builder: (context, child) {
        final t = Curves.easeInOut.transform(_pulse.value);
        const red = AppColors.danger;
        return DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            borderRadius: AppRadius.card,
            border: Border.all(
              color: red.withValues(alpha: 0.5 + 0.4 * t),
              width: 1.5,
            ),
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: AppRadius.card,
              boxShadow: [
                BoxShadow(
                  color: red.withValues(alpha: 0.25 + 0.3 * t),
                  blurRadius: 16 + 12 * t,
                  spreadRadius: 1,
                ),
                BoxShadow(
                  color: red.withValues(alpha: 0.12 + 0.1 * t),
                  blurRadius: 48,
                  spreadRadius: 6,
                ),
              ],
            ),
            child: child,
          ),
        );
      },
      child: widget.child,
    );
  }
}
