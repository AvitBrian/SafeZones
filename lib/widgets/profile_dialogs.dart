import 'package:material_ui/material_ui.dart';

import '../services/auth_service.dart';
import '../utils/snack_bar.dart';
import 'app_dialog.dart';

void showUpdateLocationDialog(BuildContext context, AuthService authProvider) {
  final locationController = TextEditingController();

  showAppDialog(
    context,
    builder: (dialogContext) => AlertDialog(
      title: const Text("Update Location"),
      content: TextField(
        controller: locationController,
        decoration: const InputDecoration(hintText: "Enter new location"),
      ),
      actions: [
        TextButton(
          onPressed: () async {
            final newLocation = locationController.text.trim();
            if (newLocation.isEmpty) return;
            Navigator.of(dialogContext).pop();
            try {
              await authProvider.updateUserLocation(newLocation);
            } catch (e) {
              debugPrint('Updating the location failed: $e');
              if (context.mounted) {
                openSnackBar(
                  context,
                  'Could not update your location',
                  ToastificationType.error,
                );
              }
            }
          },
          child: const Text("Update"),
        ),
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(),
          child: const Text("Cancel"),
        ),
      ],
    ),
  );
}
