import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../Components/textfield.dart';
import '../services/auth_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../widgets/auth/auth_form_widgets.dart';
import '../widgets/auth/auth_widgets.dart';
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

  /// On the website, shown in the form in place of a message: the text, and
  /// whether it is a problem.
  (String, bool)? _note;

  void _tell(String message, ToastificationType type) {
    if (kIsWeb) {
      setState(() => _note = (message, type != ToastificationType.success));
    } else {
      openSnackBar(context, message, type);
    }
  }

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
      _tell("Please accept the Terms & Conditions", ToastificationType.warning);
      return;
    }

    final email = emailController.text.trim();
    final password = passwordController.text.trim();

    if (email.isEmpty || password.isEmpty) {
      _tell("Please fill in all fields", ToastificationType.warning);
      return;
    }

    setState(() => _isLoading = true);

    try {
      final user = await authProvider.signInWithEmail(email, password);
      if (user == null && mounted) {
        _tell(
          authProvider.errorMessage ?? "Sign in failed",
          ToastificationType.error,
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
      _tell("Please accept the Terms & Conditions", ToastificationType.warning);
      return;
    }

    setState(() => _isLoadingGoogle = true);

    try {
      final user = await authProvider.signInWithGoogle();
      final error = authProvider.errorMessage;
      if (user == null && error != null && mounted) {
        _tell(error, ToastificationType.error);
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
      _tell(
        "Enter your email, then tap Forgot password",
        ToastificationType.warning,
      );
      return;
    }
    final error = await context.read<AuthService>().sendPasswordReset(email);
    if (!mounted) return;
    _tell(
      error ?? "Password reset email sent to $email",
      error == null ? ToastificationType.success : ToastificationType.error,
    );
  }

  @override
  Widget build(BuildContext context) {
    final dark = AppColors.isDark(context);

    // The website's panel is tighter than the phone's page, with "Forgot
    // password?" kept against its field.
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MyTextField(
          hintText: "Email",
          icon: const Icon(AppIcons.email),
          controller: emailController,
          keyboardType: TextInputType.emailAddress,
        ),
        const SizedBox(height: kIsWeb ? AppSpacing.sm : AppSpacing.md),
        PasswordField(hintText: "Password", controller: passwordController),
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: handleForgotPassword,
            style: kIsWeb
                ? TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.xs,
                    ),
                    minimumSize: Size.zero,
                    textStyle: Theme.of(context).textTheme.bodyMedium,
                  )
                : null,
            child: Text(
              "Forgot password?",
              style: TextStyle(color: AppColors.link(dark)),
            ),
          ),
        ),
        if (kIsWeb) const SizedBox(height: AppSpacing.sm),
        TermsCheckbox(
          value: _acceptedTerms,
          onChanged: (value) => setState(() {
            _acceptedTerms = value;
            _note = null;
          }),
        ),
        const SizedBox(height: kIsWeb ? AppSpacing.md : AppSpacing.sm),
        if (_note case (final text, final problem)) ...[
          FormNote(text, problem: problem),
          const SizedBox(height: AppSpacing.md),
        ],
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
    );
  }
}
