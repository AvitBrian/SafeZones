import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:safezones/screens/map_screen.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../Components/textfield.dart';
import '../models/user_model.dart';
import '../services/auth_service.dart';
import '../providers/connection_provider.dart';
import '../widgets/auth/auth_form_widgets.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../utils/next_screen.dart';
import '../utils/snack_bar.dart';
import '../theme/app_icons.dart';

class SignUpForm extends StatefulWidget {
  const SignUpForm({super.key});

  @override
  State<SignUpForm> createState() => _SignUpFormState();
}

class _SignUpFormState extends State<SignUpForm> {
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController =
      TextEditingController();
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _locationController = TextEditingController();

  final _formKey = GlobalKey<FormState>();

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _usernameController.dispose();
    _locationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = context.read<AuthService>();
    final connProvider = context.read<ConnectionProvider>();

    Future<void> handleSignUp() async {
      if (!_formKey.currentState!.validate()) return;

      final email = _emailController.text.trim();
      final password = _passwordController.text.trim();
      final username = _usernameController.text.trim();
      final location = _locationController.text.trim();

      if (!connProvider.hasInternet) {
        openSnackBar(context, "No internet connection", Colors.red);
        return;
      }

      final user = await authProvider.signUpWithEmail(email, password);
      if (!context.mounted) return;
      if (user != null) {
        // signUpWithEmail stored the default username 'User'; save the typed one.
        final success = await authProvider.saveUserData(
          UserModel(
            uid: user.uid,
            email: user.email,
            username: username.isNotEmpty ? username : user.username,
            location: location,
            profileImageUrl: user.profileImageUrl,
            emailVerified: user.emailVerified,
            flags: user.flags,
            createdAt: user.createdAt,
            firebaseUser: user.firebaseUser,
          ),
          location,
          '',
          createdAt: Timestamp.now(),
        );

        if (!context.mounted) return;
        if (success) {
          await user.firebaseUser?.sendEmailVerification();
          if (context.mounted) handleAfterSignUp();
        } else {
          openSnackBar(context, "Failed to save user data", Colors.red);
        }
      } else {
        openSnackBar(
          context,
          authProvider.errorMessage ?? "Sign up failed",
          Colors.red,
        );
      }
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.md,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const AuthGreeting(
              title: "How are you today?",
              titleStyle: AppTextStyles.headline,
              lines: ["Let's sign you up,"],
              lineStyle: AppTextStyles.body,
            ),
            const SizedBox(height: AppSpacing.lg),
            MyTextField(
              hintText: "Username",
              icon: const Icon(AppIcons.personOutline),
              controller: _usernameController,
              validator: (value) {
                if (value == null || value.isEmpty)
                  return 'Please enter a username';
                if (value.length < 3)
                  return 'Username must be at least 3 characters';
                return null;
              },
            ),
            const SizedBox(height: AppSpacing.md),
            MyTextField(
              hintText: "Email",
              icon: const Icon(AppIcons.email),
              controller: _emailController,
              validator: (value) {
                if (value == null || value.isEmpty)
                  return 'Please enter an email';
                if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$')
                    .hasMatch(value)) {
                  return 'Please enter a valid email';
                }
                return null;
              },
            ),
            const SizedBox(height: AppSpacing.md),
            MyTextField(
              hintText: "Location",
              icon: const Icon(AppIcons.place),
              controller: _locationController,
              validator: (value) {
                if (value == null || value.isEmpty)
                  return 'Please enter your location';
                return null;
              },
            ),
            const SizedBox(height: AppSpacing.md),
            PasswordField(
              hintText: "Password",
              controller: _passwordController,
              validator: (value) {
                if (value == null || value.isEmpty)
                  return 'Please enter a password';
                if (value.length < 6)
                  return 'Password must be at least 6 characters';
                return null;
              },
            ),
            const SizedBox(height: AppSpacing.md),
            PasswordField(
              hintText: "Confirm Password",
              controller: _confirmPasswordController,
              validator: (value) {
                if (value == null || value.isEmpty)
                  return 'Please confirm your password';
                if (value != _passwordController.text)
                  return 'Passwords do not match';
                return null;
              },
            ),
            const SizedBox(height: AppSpacing.lg),
            LoadingButton(
              label: "Sign Up",
              onTap: handleSignUp,
              isLoading: authProvider.isLoading,
            ),
          ],
        ),
      ),
    );
  }

  void handleAfterSignUp() {
    nextScreen(context, const MapScreen(), transition: ScreenTransition.fade);
  }
}
