import 'package:material_ui/material_ui.dart';
import '../theme/app_spacing.dart';

class MapControls extends StatelessWidget {
  final Widget? attribution;
  final List<Widget> controls;
  final Widget? sos;

  const MapControls(
      {super.key, this.attribution, this.controls = const [], this.sos});

  /// The space kept above the bar includes the raised +, which sits in the
  /// middle, so the buttons on the right can come down into it.
  static const double dropBy = 22;

  @override
  Widget build(BuildContext context) => Transform.translate(
        offset: const Offset(0, dropBy),
        child: Align(
          alignment: Alignment.bottomCenter,
          child: Padding(
            padding:
                const EdgeInsets.symmetric(horizontal: AppSpacing.screenEdge),
            child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Expanded(
                child: Align(
                    alignment: Alignment.bottomLeft,
                    child: attribution ?? const SizedBox.shrink()),
              ),
              Column(
                  mainAxisSize: MainAxisSize.min,
                  spacing: AppSpacing.sm,
                  children: [...controls, if (sos != null) sos!]),
            ]),
          ),
        ),
      );
}
