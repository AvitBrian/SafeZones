import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../providers/map_provider.dart';
import '../../services/auth_service.dart';
import '../../theme/app_colors.dart';
import '../../utils/snack_bar.dart';
import '../app_dialog.dart';

/// The user's flags are hidden, as "Remove all my flags" does, not deleted.
/// The app's first page switches to sign-in by itself.
void confirmDeleteAccount(BuildContext context) {
  final authService = context.read<AuthService>();
  final mapProvider = context.read<MapProvider>();
  final navigator = Navigator.of(context);

  showAppDialog(
    context,
    builder: (dialogContext) => AlertDialog(
      title: const Text("Delete Account"),
      content: const Text(
        "Are you sure you want to delete your account? This action cannot be undone.",
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialogContext),
          child: const Text("Cancel"),
        ),
        TextButton(
          onPressed: () async {
            Navigator.pop(dialogContext);
            try {
              await mapProvider.removeAllFlagsOf(authService.currentUser!.uid);
            } catch (e) {
              debugPrint('Hiding flags failed: $e');
              if (context.mounted) {
                openSnackBar(
                  context,
                  "Couldn't remove your flags. Check your connection and retry.",
                  ToastificationType.error,
                );
              }
              return;
            }
            final error = await authService.deleteAccount();
            if (error != null) {
              if (context.mounted) {
                openSnackBar(context, error, ToastificationType.error);
              }
              return;
            }
            navigator.popUntil((route) => route.isFirst);
          },
          child: const Text(
            "Delete",
            style: TextStyle(color: AppColors.dangerOnDark),
          ),
        ),
      ],
    ),
  );
}
