import 'package:material_ui/material_ui.dart';

import '../theme/app_spacing.dart';

class ReadableWidth extends StatelessWidget {
  final Widget child;

  const ReadableWidth({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppSizes.readableWidth),
        child: child,
      ),
    );
  }
}
