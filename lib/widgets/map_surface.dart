import 'package:material_ui/material_ui.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// A solid panel over the website's map. The map is a web page element under
/// the app, so without [PointerInterceptor] it would also take the clicks and
/// scrolls meant for the panel.
class MapSurface extends StatelessWidget {
  final Widget child;
  final BorderRadius radius;
  final Color color;

  const MapSurface({
    super.key,
    required this.child,
    this.radius = AppRadius.panel,
    this.color = AppColors.chrome,
  });

  @override
  Widget build(BuildContext context) => PointerInterceptor(
    child: Material(
      color: color,
      elevation: 3,
      shadowColor: AppColors.shadow,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: child,
    ),
  );
}
