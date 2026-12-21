import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_speed_dial/flutter_speed_dial.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../providers/settings_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_icons.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../utils/snack_bar.dart';

/// Rwanda's general emergency line (gov.rw/emergency).
const String emergencyNumber = '112';

/// "0788 123 456" -> "250788123456" (international, no +).
String rwandaNumber(String contact) {
  final digits = contact.replaceAll(RegExp(r'[^\d]'), '');
  if (digits.startsWith('25')) return digits;
  return digits.startsWith('0') ? '250${digits.substring(1)}' : '250$digits';
}

/// Kept apart from the bottom bar so it is never pressed by accident. The
/// choices open in the overlay, so the cards and bar never move.
class SosButton extends StatelessWidget {
  final LatLng userLocation;

  const SosButton({super.key, required this.userLocation});

  static const String semanticLabel = 'SOS: call or message for help';

  @override
  Widget build(BuildContext context) {
    final onWhatsApp = context.watch<SettingsProvider>().contactOnWhatsApp;
    // The package's own label never wraps, so with large text it pushes the
    // buttons off a phone screen. This one leaves room for the button and
    // the screen edges on both sides.
    final labelWidth =
        MediaQuery.sizeOf(context).width -
        AppSizes.minTapTarget -
        2 * AppSpacing.screenEdge -
        AppSpacing.md;
    SpeedDialChild option(IconData icon, String label, VoidCallback onTap) =>
        SpeedDialChild(
          child: Icon(icon, size: AppSizes.icon),
          labelWidget: Container(
            constraints: BoxConstraints(maxWidth: labelWidth),
            margin: const EdgeInsets.only(right: AppSpacing.md),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.xs,
            ),
            decoration: const BoxDecoration(
              color: AppColors.chrome,
              borderRadius: AppRadius.small,
            ),
            child: Text(
              label,
              style: AppTextStyles.label.copyWith(color: AppColors.onPrimary),
            ),
          ),
          backgroundColor: AppColors.danger,
          foregroundColor: AppColors.onPrimary,
          onTap: onTap,
        );
    return SpeedDial(
      tooltip: semanticLabel,
      backgroundColor: AppColors.danger,
      foregroundColor: AppColors.onPrimary,
      overlayColor: AppColors.scrim,
      overlayOpacity: 1,
      buttonSize: const Size.square(AppSizes.sosButton),
      childrenButtonSize: const Size.square(AppSizes.minTapTarget),
      onOpen: HapticFeedback.mediumImpact,
      activeChild: const Icon(AppIcons.close, size: AppSizes.icon),
      children: [
        option(AppIcons.phone, 'Call my contact', () => _callContact(context)),
        option(
          AppIcons.chat,
          onWhatsApp ? 'WhatsApp my location' : 'Text my location',
          () => _sendLocation(context),
        ),
        option(
          AppIcons.sos,
          'Call $emergencyNumber',
          () => _call(context, emergencyNumber),
        ),
      ],
      child: Text(
        'SOS',
        style: AppTextStyles.label.copyWith(
          color: AppColors.onPrimary,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  String? _contact(BuildContext context) {
    final contact = context.read<SettingsProvider>().emergencyContact;
    if (contact.isNotEmpty) return contact;
    openSnackBar(
      context,
      'Set an emergency contact in Settings first',
      ToastificationType.error,
    );
    return null;
  }

  void _callContact(BuildContext context) {
    final contact = _contact(context);
    if (contact != null) _call(context, '+${rwandaNumber(contact)}');
  }

  Future<void> _call(BuildContext context, String number) =>
      _launch(context, Uri.parse('tel:$number'), 'Phone');

  /// Falls back to SMS when the contact or this phone has no WhatsApp.
  Future<void> _sendLocation(BuildContext context) async {
    final contact = _contact(context);
    if (contact == null) return;
    final number = rwandaNumber(contact);
    final message =
        "Hey, might be in danger! \n \nMy location: \n"
        "https://www.google.com/maps/search/?api=1&query="
        "${userLocation.latitude},${userLocation.longitude}";
    var useWhatsApp = context.read<SettingsProvider>().contactOnWhatsApp;
    // iOS lists "whatsapp" in Info.plist so this query is allowed.
    if (useWhatsApp && !await canLaunchUrl(Uri.parse('whatsapp://send'))) {
      useWhatsApp = false;
      if (context.mounted) {
        openSnackBar(
          context,
          'WhatsApp is not on this phone, so a text message opens instead',
          ToastificationType.warning,
        );
      }
    }
    if (!context.mounted) return;
    final text = Uri.encodeComponent(message);
    if (useWhatsApp) {
      await _launch(
        context,
        Uri.parse('https://wa.me/$number?text=$text'),
        'WhatsApp',
      );
    } else {
      // Spaces as %20, not +, which Messages would show as plus signs.
      await _launch(
        context,
        Uri(scheme: 'sms', path: '+$number', query: 'body=$text'),
        'Messages',
      );
    }
  }

  Future<void> _launch(BuildContext context, Uri url, String app) async {
    try {
      if (await launchUrl(url, mode: LaunchMode.externalApplication)) return;
    } catch (e) {
      debugPrint('Could not open $app: $e');
    }
    if (context.mounted) {
      openSnackBar(context, 'Could not open $app', ToastificationType.error);
    }
  }
}
