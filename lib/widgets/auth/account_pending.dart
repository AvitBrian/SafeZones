import 'package:firebase_auth/firebase_auth.dart';
import 'package:material_ui/material_ui.dart';
import 'package:lottie/lottie.dart';
import 'package:provider/provider.dart';

import '../../services/auth_errors.dart';
import '../../services/auth_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';
import 'auth_form_widgets.dart';

/// What a signed-in account still needs before the map opens: a confirmed
/// email, then the owner's approval. Shown in place of the sign-in form.
class AccountPending extends StatefulWidget {
  const AccountPending({super.key});

  @override
  State<AccountPending> createState() => _AccountPendingState();
}

class _AccountPendingState extends State<AccountPending> {
  /// The text, and whether it is a problem.
  (String, bool)? _note;
  bool _checking = false;

  Future<void> _check(AuthService auth) async {
    setState(() => _checking = true);
    (String, bool)? note;
    try {
      await auth.reloadUser();
      if (!auth.emailConfirmed) {
        note = (
          "Your email isn't confirmed yet. Open the link we sent, then try "
              'again.',
          true,
        );
      }
    } on FirebaseAuthException catch (e) {
      note = (authErrorMessage(e), true);
    } finally {
      if (mounted) {
        setState(() {
          _checking = false;
          _note = note;
        });
      }
    }
  }

  Future<void> _sendAgain(AuthService auth) async {
    final error = await auth.sendVerificationAgain();
    if (!mounted) return;
    setState(
      () => _note = error == null
          ? ('We sent a new link to ${auth.currentUser?.email}.', false)
          : (error, true),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthService>();
    final dark = AppColors.isDark(context);
    final verify = !auth.emailConfirmed;
    final body = AppTextStyles.bodySmall.copyWith(
      color: AppColors.subtext(dark),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Plays once and stays on its last frame.
        Lottie.asset(
          'assets/animations/Animation2.json',
          height: AppSizes.illustration,
          repeat: false,
          controller: MediaQuery.disableAnimationsOf(context)
              ? const AlwaysStoppedAnimation(1.0)
              : null,
        ),
        const SizedBox(height: AppSpacing.md),
        Semantics(
          header: true,
          child: Text(
            verify ? 'Check your email' : 'Waiting for approval',
            textAlign: TextAlign.center,
            style: AppTextStyles.title.copyWith(color: AppColors.heading(dark)),
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        if (verify)
          Text.rich(
            TextSpan(
              text: 'We sent a link to ',
              children: [
                TextSpan(
                  text: auth.currentUser?.email,
                  style: TextStyle(
                    color: AppColors.heading(dark),
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const TextSpan(
                  text:
                      '. Open it to confirm your email, then come back to '
                      'this page.',
                ),
              ],
            ),
            textAlign: TextAlign.center,
            style: body,
          )
        else ...[
          Text(
            'SafeZones is open to a small group while it is being tested. '
            'Your email is confirmed and your account is waiting to be '
            'approved.',
            textAlign: TextAlign.center,
            style: body,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            'This page opens the map by itself as soon as it is approved.',
            textAlign: TextAlign.center,
            style: body,
          ),
        ],
        const SizedBox(height: AppSpacing.lg),
        if (_note case (final text, final problem)) ...[
          FormNote(text, problem: problem),
          const SizedBox(height: AppSpacing.md),
        ],
        if (verify) ...[
          LoadingButton(
            label: "I've confirmed my email",
            onTap: () => _check(auth),
            isLoading: _checking,
          ),
          TextButton(
            onPressed: () => _sendAgain(auth),
            child: const Text('Send the link again'),
          ),
        ],
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('Wrong account?', style: body),
            TextButton(onPressed: auth.signOut, child: const Text('Sign out')),
          ],
        ),
      ],
    );
  }
}
