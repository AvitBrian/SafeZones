import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../providers/settings_provider.dart';
import '../services/auth_service.dart';
import '../theme/app_colors.dart';

void showUpdateLocationDialog(BuildContext context, AuthService authProvider) {
  final settingsProvider = Provider.of<SettingsProvider>(
    context,
    listen: false,
  );
  final dark = settingsProvider.darkMode;
  TextEditingController locationController = TextEditingController();

  showDialog(
    context: context,
    builder: (context) {
      return AlertDialog(
        backgroundColor: AppColors.surface(dark),
        title: Text(
          "Update Location",
          style: TextStyle(color: AppColors.text(dark)),
        ),
        content: TextField(
          controller: locationController,
          decoration: InputDecoration(
            hintText: "Enter new location",
            hintStyle: TextStyle(color: AppColors.hint(dark)),
          ),
          style: TextStyle(color: AppColors.text(dark)),
        ),
        actions: [
          TextButton(
            onPressed: () {
              String newLocation = locationController.text.trim();
              if (newLocation.isNotEmpty) {
                authProvider.updateUserLocation(newLocation);
                Navigator.of(context).pop();
              }
            },
            child: Text(
              "Update",
              style: TextStyle(color: AppColors.link(dark)),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(
              "Cancel",
              style: TextStyle(color: AppColors.subtext(dark)),
            ),
          ),
        ],
      );
    },
  );
}
