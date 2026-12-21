import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../screens/auth_screen.dart';
import '../../services/auth_service.dart';
import '../../services/firestore_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_theme.dart';
import '../../theme/app_spacing.dart';
import '../../utils/next_screen.dart';
import '../../utils/snack_bar.dart';

void confirmDeleteAccount(BuildContext context) async {
  final authService = Provider.of<AuthService>(context, listen: false);
  final userId = authService.currentUser?.uid;

  showDialog(
    context: context,
    builder: (dialogContext) => Theme(
      data: AppTheme.chrome(Theme.of(dialogContext)),
      child: AlertDialog(
        backgroundColor: AppColors.chrome,
        title: const Text(
          "Delete Account",
          style: TextStyle(color: AppColors.onPrimary),
        ),
        content: const Text(
          "Are you sure you want to delete your account? This action cannot be undone.",
          style: TextStyle(color: AppColors.onPrimaryMuted),
        ),
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.card),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text(
              "Cancel",
              style: TextStyle(color: AppColors.linkOnDark),
            ),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(dialogContext);
              if (userId != null)
                await FirestoreService().deleteUserFlags(userId);
              final deleted = await authService.deleteAccount();
              if (!context.mounted) return;
              if (!deleted) {
                openSnackBar(
                  context,
                  "Couldn't delete your account. Sign out, sign in again and retry.",
                  Colors.red,
                );
                return;
              }
              nextScreenReplacement(
                context,
                const AuthScreen(),
                transition: ScreenTransition.fade,
              );
            },
            child: const Text(
              "Delete",
              style: TextStyle(color: AppColors.dangerOnDark),
            ),
          ),
        ],
      ),
    ),
  );
}
