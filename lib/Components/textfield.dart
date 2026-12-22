import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:safezones/theme/app_colors.dart';
import 'package:safezones/theme/app_spacing.dart';
import 'package:safezones/theme/app_text_styles.dart';

class MyTextField extends StatelessWidget {
  final String? hintText;
  final TextEditingController? controller;
  final bool obscureText;
  final BorderRadius? roundness;
  final Icon? icon;
  final Widget? suffixIcon;
  final String? Function(String?)? validator;
  final TextInputType? keyboardType;
  final int? maxLines;
  final bool enabled;

  const MyTextField({
    super.key,
    this.hintText,
    this.controller,
    this.obscureText = false,
    this.roundness,
    this.icon,
    this.suffixIcon,
    this.validator,
    this.keyboardType,
    this.maxLines = 1,
    this.enabled = true,
  });

  @override
  Widget build(BuildContext context) {
    // Outline at 3:1 or more so the field stands out from the page. On the
    // website the fields are light on the dark panel (14.7:1), which sets
    // them apart without one.
    final dark = !kIsWeb && AppColors.isDark(context);
    final radius = roundness ?? AppRadius.card;
    OutlineInputBorder outline(Color color, [double width = 1]) =>
        OutlineInputBorder(
          borderRadius: radius,
          borderSide: BorderSide(color: color, width: width),
        );

    return TextFormField(
      style: AppTextStyles.body.copyWith(color: AppColors.fieldText(dark)),
      decoration: InputDecoration(
        prefixIcon: icon,
        prefixIconColor: AppColors.accent(dark),
        suffixIconColor: AppColors.accent(dark),
        suffixIcon: suffixIcon,
        hintText: hintText,
        hintStyle: TextStyle(color: AppColors.fieldHint(dark)),
        enabledBorder: kIsWeb
            ? OutlineInputBorder(
                borderRadius: radius,
                borderSide: BorderSide.none,
              )
            : outline(AppColors.fieldOutline(dark)),
        focusedBorder: outline(AppColors.accent(dark), 2),
        errorBorder: outline(AppColors.dangerText(dark)),
        focusedErrorBorder: outline(AppColors.dangerText(dark), 2),
        errorStyle: TextStyle(color: AppColors.dangerText(dark)),
        fillColor: AppColors.fieldFill(dark),
        filled: true,
        contentPadding: const EdgeInsets.symmetric(
          vertical: AppSpacing.md,
          horizontal: AppSpacing.md,
        ),
      ),
      controller: controller,
      obscureText: obscureText,
      validator: validator,
      keyboardType: keyboardType,
      maxLines: maxLines,
      enabled: enabled,
    );
  }
}
