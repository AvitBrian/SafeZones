import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:safezones/screens/map_screen.dart';

import '../Components/textfield.dart';
import '../services/auth_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../widgets/auth/auth_form_widgets.dart';
import '../widgets/auth/auth_widgets.dart';
import '../utils/next_screen.dart';
import '../utils/snack_bar.dart';
import '../theme/app_icons.dart';

class SignInForm extends StatefulWidget {
  const SignInForm({super.key});

  @override
  State<SignInForm> createState() => _SignInFormState();
}

class _SignInFormState extends State<SignInForm> {
  bool _isLoadingGoogle = false;
  bool _isLoading = false;
  bool _acceptedTerms = false;
  final TextEditingController emailController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  Future<void> handleEmailAndPasswordSignIn() async {
    final authProvider = context.read<AuthService>();
    authProvider.clearError();

    if (!_acceptedTerms) {
      openSnackBar(
        context,
        "Please accept the Terms & Conditions",
        Colors.orange,
      );
      return;
    }

    final email = emailController.text.trim();
    final password = passwordController.text.trim();

    if (email.isEmpty || password.isEmpty) {
      openSnackBar(context, "Please fill in all fields", Colors.orange);
      return;
    }

    setState(() => _isLoading = true);

    try {
      final user = await authProvider.signInWithEmail(email, password);
      if (!mounted) return;
      if (user != null) {
        handleAfterLogin();
      } else {
        openSnackBar(
          context,
          authProvider.errorMessage ?? "Sign in failed",
          Colors.red,
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> handleGoogleSignIn() async {
    final authProvider = context.read<AuthService>();
    authProvider.clearError();

    if (!_acceptedTerms) {
      openSnackBar(
        context,
        "Please accept the Terms & Conditions",
        Colors.orange,
      );
      return;
    }

    setState(() => _isLoadingGoogle = true);

    try {
      final user = await authProvider.signInWithGoogle();
      if (!mounted) return;
      if (user != null) {
        handleAfterLogin();
      } else {
        if (authProvider.errorMessage != null) {
          openSnackBar(context, authProvider.errorMessage!, Colors.red);
        }
      }
    } finally {
      if (mounted) {
        setState(() => _isLoadingGoogle = false);
      }
    }
  }

  Future<void> handleForgotPassword() async {
    final email = emailController.text.trim();
    if (email.isEmpty) {
      openSnackBar(
        context,
        "Enter your email, then tap Forgot password",
        Colors.orange,
      );
      return;
    }
    final error = await context.read<AuthService>().sendPasswordReset(email);
    if (!mounted) return;
    openSnackBar(
      context,
      error ?? "Password reset email sent to $email",
      error == null ? Colors.green : Colors.red,
    );
  }

  @override
  Widget build(BuildContext context) {
    final dark = AppColors.isDark(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.md,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Image.asset(
              'assets/images/logo_${dark ? 'dark' : 'light'}.png',
              height: 45,
              semanticLabel: 'SafeZones',
            ),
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
          MyTextField(
            hintText: "Email",
            icon: const Icon(AppIcons.email),
            controller: emailController,
            keyboardType: TextInputType.emailAddress,
          ),
          const SizedBox(height: AppSpacing.md),
          PasswordField(hintText: "Password", controller: passwordController),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton(
              onPressed: handleForgotPassword,
              child: Text(
                "Forgot password?",
                style: TextStyle(color: AppColors.link(dark)),
              ),
            ),
          ),
          TermsCheckbox(
            value: _acceptedTerms,
            onChanged: (value) => setState(() => _acceptedTerms = value),
          ),
          const SizedBox(height: AppSpacing.sm),
          LoadingButton(
            label: "Sign In",
            onTap: handleEmailAndPasswordSignIn,
            isLoading: _isLoading,
          ),
          const SizedBox(height: AppSpacing.md),
          const OrDivider(text: "or"),
          const SizedBox(height: AppSpacing.md),
          GoogleSignInButton(
            isLoading: _isLoadingGoogle,
            onTap: handleGoogleSignIn,
          ),
        ],
      ),
    );
  }

  void handleAfterLogin() async {
    if (!mounted) return;
    try {
      await Future.delayed(const Duration(seconds: 2));
      if (!mounted) return;
      nextScreenReplacement(
        context,
        const MapScreen(),
        transition: ScreenTransition.fade,
      );
    } catch (e) {
      if (!mounted) return;
      openSnackBar(context, "An error occurred", Colors.red);
    }
  }
}
