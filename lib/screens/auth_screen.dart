import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../services/auth_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../pages/sign_in.dart';
import '../pages/sign_up.dart';

class AuthScreen extends StatelessWidget {
  const AuthScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final dark = AppColors.isDark(context);
    final background = AppColors.background(dark);
    final iconBrightness = dark ? Brightness.light : Brightness.dark;
    SystemChrome.setSystemUIOverlayStyle(
      SystemUiOverlayStyle(
        statusBarColor: background,
        systemNavigationBarColor: background,
        systemNavigationBarIconBrightness: iconBrightness,
        statusBarIconBrightness: iconBrightness,
      ),
    );

    final authService = Provider.of<AuthService>(context);
    final signIn = authService.showSignIn;

    return Scaffold(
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
                  constraints: const BoxConstraints(maxWidth: 480),
                  child: Column(
                    children: [
                      signIn ? const SignInForm() : const SignUpForm(),
                      const Spacer(),
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              signIn ? "Not a member?" : "Already a member?",
                              style: TextStyle(color: AppColors.subtext(dark)),
                            ),
                            TextButton(
                              onPressed: authService.toggleAuthState,
                              child: Text(
                                signIn ? "Register" : "Log in",
                                style: TextStyle(color: AppColors.link(dark)),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
