import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../Components/terms_sheet.dart';
import '../../services/auth_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';

class TermsCheckbox extends StatelessWidget {
  final bool value;
  final ValueChanged<bool> onChanged;

  const TermsCheckbox({
    super.key,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final dark = AppColors.isDark(context);
    return Column(
      children: [
        Row(
          children: [
            Checkbox(
              value: value,
              activeColor: AppColors.buttonFill(dark),
              checkColor: AppColors.onButton(dark),
              side: BorderSide(color: AppColors.fieldOutline(dark), width: 1.5),
              onChanged: (checked) => onChanged(checked ?? false),
            ),
            Expanded(
              child: TextButton(
                onPressed: () => TermsSheet.show(context),
                style: TextButton.styleFrom(
                  padding: EdgeInsets.zero,
                  alignment: Alignment.centerLeft,
                ),
                child: Text.rich(
                  TextSpan(
                    text: 'I agree to the ',
                    // Body text, not the button's bold label.
                    style: Theme.of(context).textTheme.bodyMedium!
                        .copyWith(color: AppColors.text(dark)),
                    children: [
                      TextSpan(
                        text: 'Terms & Conditions',
                        style: TextStyle(
                          color: AppColors.link(dark),
                          decoration: TextDecoration.underline,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class OrDivider extends StatelessWidget {
  final String text;

  const OrDivider({super.key, required this.text});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Divider(
            thickness: 1,
            color: AppColors.divider(AppColors.isDark(context)),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(AppSpacing.sm),
          child: Text(
            text,
            style: TextStyle(
              color: AppColors.subtext(AppColors.isDark(context)),
            ),
          ),
        ),
        Expanded(
          child: Divider(
            thickness: 1,
            color: AppColors.divider(AppColors.isDark(context)),
          ),
        ),
      ],
    );
  }
}

class GoogleSignInButton extends StatelessWidget {
  final bool isLoading;
  final VoidCallback onTap;

  const GoogleSignInButton({
    super.key,
    required this.isLoading,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    // White with a hairline on the website's light card.
    final dark = !kIsWeb && AppColors.isDark(context);
    return Semantics(
      button: true,
      label: 'Sign in with Google',
      excludeSemantics: true,
      onTap: isLoading ? null : onTap,
      child: SizedBox(
        height: kIsWeb ? AppSizes.minTapTarget : AppSizes.authButton,
        child: OutlinedButton(
          onPressed: isLoading ? null : onTap,
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.heading(dark),
            backgroundColor: AppColors.background(dark),
            side: BorderSide(
              color: kIsWeb
                  ? AppColors.divider(false)
                  : AppColors.fieldOutline(dark),
            ),
            shape: const RoundedRectangleBorder(borderRadius: AppRadius.card),
          ),
          child: isLoading
              ? SizedBox.square(
                  dimension: 24,
                  child: CircularProgressIndicator(
                    color: AppColors.link(dark),
                    strokeWidth: 3,
                  ),
                )
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Image.asset(
                      'assets/images/google.png',
                      height: 20,
                      width: 20,
                    ),
                    const SizedBox(width: AppSpacing.md),
                    Flexible(
                      child: Text(
                        'Sign in with Google',
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.label.copyWith(
                          color: AppColors.heading(dark),
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

/// Switches between the sign-in and sign-up forms.
class AuthSwitch extends StatelessWidget {
  const AuthSwitch({super.key});

  @override
  Widget build(BuildContext context) {
    final dark = AppColors.isDark(context);
    final auth = context.watch<AuthService>();
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          auth.showSignIn ? "Not a member?" : "Already a member?",
          style: TextStyle(color: AppColors.subtext(dark)),
        ),
        TextButton(
          onPressed: auth.toggleAuthState,
          child: Text(
            auth.showSignIn ? "Register" : "Log in",
            style: TextStyle(color: AppColors.link(dark)),
          ),
        ),
      ],
    );
  }
}
