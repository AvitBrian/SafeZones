import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';

import '../../Components/button.dart';
import '../../Components/textfield.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';
import '../../theme/app_icons.dart';

class AuthGreeting extends StatelessWidget {
  final String title;
  final TextStyle titleStyle;
  final List<String> lines;
  final TextStyle? lineStyle;

  const AuthGreeting({
    super.key,
    required this.title,
    required this.titleStyle,
    required this.lines,
    this.lineStyle,
  });

  @override
  Widget build(BuildContext context) {
    final color = AppColors.heading(AppColors.isDark(context));
    return Align(
      alignment: Alignment.centerLeft,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(title, style: titleStyle.copyWith(color: color)),
          ),
          const SizedBox(height: AppSpacing.sm),
          for (final line in lines)
            Text(
              line,
              style: (lineStyle ?? AppTextStyles.body).copyWith(
                color: AppColors.subtext(AppColors.isDark(context)),
              ),
            ),
        ],
      ),
    );
  }
}

/// What went wrong, or went through, under the website's form: the page
/// shows no messages before sign-in.
class FormNote extends StatelessWidget {
  final String text;
  final bool problem;

  const FormNote(this.text, {super.key, required this.problem});

  @override
  Widget build(BuildContext context) {
    final dark = AppColors.isDark(context);
    return Semantics(
      liveRegion: true,
      child: Text(
        text,
        style: AppTextStyles.bodySmall.copyWith(
          color: problem
              ? AppColors.dangerText(dark)
              : dark
              ? AppColors.successOnDark
              : AppColors.success,
        ),
      ),
    );
  }
}

class LoadingButton extends StatelessWidget {
  final String label;
  final VoidCallback onTap;
  final bool isLoading;
  final double width;

  const LoadingButton({
    super.key,
    required this.label,
    required this.onTap,
    required this.isLoading,
    this.width = double.infinity,
  });

  @override
  Widget build(BuildContext context) {
    final dark = AppColors.isDark(context);
    return Stack(
      children: [
        MyButton(
          label: label,
          onTap: isLoading ? () {} : onTap,
          width: width,
          height: kIsWeb ? AppSizes.minTapTarget : AppSizes.authButton,
          roundness: AppRadius.card,
          backgroundColor: AppColors.buttonFill(dark),
          color: AppColors.onButton(dark),
        ),
        if (isLoading)
          Positioned.fill(
            child: Container(
              decoration: BoxDecoration(
                borderRadius: AppRadius.card,
                color: AppColors.buttonFill(dark),
              ),
              child: Center(
                child: SizedBox.square(
                  dimension: 24,
                  child: CircularProgressIndicator(
                    color: AppColors.onButton(dark),
                    strokeWidth: 3,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class PasswordField extends StatefulWidget {
  final String hintText;
  final TextEditingController controller;
  final String? Function(String?)? validator;

  const PasswordField({
    super.key,
    required this.hintText,
    required this.controller,
    this.validator,
  });

  @override
  State<PasswordField> createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _obscure = true;

  @override
  Widget build(BuildContext context) {
    return MyTextField(
      hintText: widget.hintText,
      icon: const Icon(AppIcons.lock),
      controller: widget.controller,
      obscureText: _obscure,
      suffixIcon: IconButton(
        tooltip: _obscure ? 'Show password' : 'Hide password',
        icon: Icon(_obscure ? AppIcons.visible : AppIcons.hidden),
        onPressed: () => setState(() => _obscure = !_obscure),
      ),
      validator: widget.validator,
    );
  }
}
