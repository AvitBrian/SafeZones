import 'package:material_ui/material_ui.dart';
import 'package:skeletonizer/skeletonizer.dart';

import '../theme/app_colors.dart';

/// [child], rows shaped like the real ones, drawn as shimmering shapes while
/// the content loads.
class LoadingRows extends StatelessWidget {
  final bool dark;
  final bool enabled;
  final Widget child;

  const LoadingRows({
    super.key,
    required this.dark,
    this.enabled = true,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final base = dark ? AppColors.chromeRaised : AppColors.surfaceLight;
    return Skeletonizer(
      enabled: enabled,
      effect: ShimmerEffect(
        baseColor: base,
        highlightColor: dark
            ? Color.alphaBlend(AppColors.divider(true), base)
            : AppColors.backgroundLight,
      ),
      child: child,
    );
  }
}
