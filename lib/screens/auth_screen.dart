import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../services/auth_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../pages/sign_in.dart';
import '../pages/sign_up.dart';
import '../widgets/auth/account_pending.dart';
import '../widgets/auth/auth_form_widgets.dart';
import '../widgets/auth/auth_widgets.dart';

class AuthScreen extends StatelessWidget {
  const AuthScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final dark = AppColors.isDark(context);
    final background = AppColors.background(dark);
    final iconBrightness = dark ? Brightness.light : Brightness.dark;
    final auth = Provider.of<AuthService>(context);
    final signIn = auth.showSignIn;
    final logo = 'assets/images/logo_${dark ? 'dark' : 'light'}.png';
    final form = auth.isSignedIn
        ? <Widget>[
            Center(
              child: Image.asset(logo, height: 45, semanticLabel: 'SafeZones'),
            ),
            const SizedBox(height: AppSpacing.xl),
            const AccountPending(),
          ]
        : signIn
        ? <Widget>[
            Center(
              child: Image.asset(logo, height: 45, semanticLabel: 'SafeZones'),
            ),
            const SizedBox(height: AppSpacing.xl),
            const AuthGreeting(
              title: "Hi there!",
              titleStyle: AppTextStyles.display,
              lines: [
                "Welcome back, you've been missed.",
                'Sign in to continue.',
              ],
            ),
            const SizedBox(height: AppSpacing.xl),
            const SignInForm(),
          ]
        : const <Widget>[
            AuthGreeting(
              title: "How are you today?",
              titleStyle: AppTextStyles.display,
              lines: ["Let's sign you up,"],
            ),
            SizedBox(height: AppSpacing.lg),
            SignUpForm(),
          ];

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: background,
        systemNavigationBarColor: background,
        systemNavigationBarIconBrightness: iconBrightness,
        statusBarIconBrightness: iconBrightness,
      ),
      child: Scaffold(
        backgroundColor: background,
        body: SafeArea(
          // Scrolls only when the form doesn't fit (keyboard, small phone, big text).
          child: CustomScrollView(
            slivers: [
              SliverFillRemaining(
                hasScrollBody: false,
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: AppSizes.authCardWidth,
                    ),
                    child: Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(
                            AppSpacing.lg,
                            AppSpacing.lg,
                            AppSpacing.lg,
                            AppSpacing.md,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: form,
                          ),
                        ),
                        const Spacer(),
                        if (!auth.isSignedIn)
                          const Padding(
                            padding: EdgeInsets.only(bottom: AppSpacing.sm),
                            child: AuthSwitch(),
                          ),
                      ],
                    ),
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
