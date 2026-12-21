import 'package:material_ui/material_ui.dart';
import 'package:lottie/lottie.dart' as lottie;

import '../theme/app_colors.dart';

class LoadingOverlay extends StatelessWidget {
  static const String mapLoading = 'assets/animations/map_loading.json';
  static const String predictionsLoading =
      'assets/animations/predictions_loading.json';

  final String animation;
  final double size;

  const LoadingOverlay({super.key, required this.animation, this.size = 250});

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: Container(
        color: AppColors.loadingBarrier,
        child: Center(
          child: lottie.Lottie.asset(
            animation,
            width: size,
            height: size,
            fit: BoxFit.contain,
          ),
        ),
      ),
    );
  }
}
