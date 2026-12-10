import 'package:material_ui/material_ui.dart';
import 'package:safezones/theme/app_colors.dart';
import 'package:safezones/theme/app_text_styles.dart';
import 'package:safezones/theme/app_spacing.dart';

class MyButton extends StatelessWidget {
  final String? label;
  final double? width;
  final double? height;
  final BorderRadius? roundness;
  final Color? color;
  final Color? backgroundColor;
  final Function() onTap;

  const MyButton(
      {super.key,
      this.label,
      this.backgroundColor,
      this.width,
      this.height = 50,
      this.color,
      required this.onTap,
      this.roundness});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
            height: height,
            width: width,
            decoration: BoxDecoration(
                color: backgroundColor ?? AppColors.primary,
                borderRadius: roundness ?? AppRadius.card),
            child: Center(
              child: Text(
                label!,
                // White on navy (11.9:1); black54 read at 1.5:1.
                style: AppTextStyles.label
                    .copyWith(color: color ?? AppColors.onPrimary),
              ),
            )),
      ),
    );
  }
}
