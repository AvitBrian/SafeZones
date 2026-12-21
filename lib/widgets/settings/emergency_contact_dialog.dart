import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_native_contact_picker/flutter_native_contact_picker.dart';

import '../../providers/settings_provider.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_icons.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';
import '../../theme/app_theme.dart';

/// The native picker needs no contacts permission. No app can check whether
/// someone else uses WhatsApp, so the user says so.
void showEmergencyContactDialog(
  BuildContext context,
  SettingsProvider settings,
) {
  final controller = TextEditingController(text: settings.emergencyContact);
  var onWhatsApp = settings.contactOnWhatsApp;
  final muted = AppTextStyles.bodySmall.copyWith(
    color: AppColors.onPrimaryMuted,
  );

  showDialog(
    context: context,
    builder: (context) => Theme(
      data: AppTheme.chrome(Theme.of(context)),
      child: StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          backgroundColor: AppColors.chrome,
          title: const Text(
            'Emergency contact',
            style: TextStyle(color: AppColors.onPrimary),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Browsers can't open the phone's contacts.
                if (!kIsWeb) ...[
                  OutlinedButton.icon(
                    icon: const Icon(AppIcons.profile),
                    label: const Text('Choose from contacts'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.linkOnDark,
                      side: const BorderSide(color: AppColors.linkOnDark),
                    ),
                    onPressed: () async {
                      final picked = await FlutterNativeContactPicker()
                          .selectPhoneNumber();
                      final number =
                          picked?.selectedPhoneNumber ??
                          picked?.phoneNumbers?.firstOrNull;
                      if (number != null)
                        setState(() => controller.text = number);
                    },
                  ),
                  const SizedBox(height: AppSpacing.md),
                ],
                TextField(
                  controller: controller,
                  style: const TextStyle(color: AppColors.onPrimary),
                  decoration: const InputDecoration(
                    filled: true,
                    fillColor: AppColors.chromeRaised,
                    labelText: kIsWeb ? 'Phone number' : 'Or type the number',
                    labelStyle: TextStyle(color: AppColors.onPrimaryMuted),
                  ),
                  keyboardType: TextInputType.phone,
                ),
                SwitchListTile.adaptive(
                  contentPadding: EdgeInsets.zero,
                  title: const Text(
                    'They use WhatsApp',
                    style: TextStyle(color: AppColors.onPrimary),
                  ),
                  subtitle: Text(
                    onWhatsApp
                        ? 'SOS sends your location on WhatsApp'
                        : 'SOS sends your location by text message',
                    style: muted,
                  ),
                  value: onWhatsApp,
                  activeThumbColor: AppColors.linkOnDark,
                  onChanged: (value) => setState(() => onWhatsApp = value),
                ),
                Text(
                  'Calls and messages use your phone plan, so your '
                  'provider may charge for them.',
                  style: muted,
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text(
                'Cancel',
                style: TextStyle(color: AppColors.onPrimaryMuted),
              ),
            ),
            TextButton(
              onPressed: () {
                settings.setEmergencyContact(
                  controller.text.trim(),
                  onWhatsApp: onWhatsApp,
                );
                Navigator.pop(context);
              },
              child: const Text(
                'Save',
                style: TextStyle(color: AppColors.linkOnDark),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
