import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../providers/settings_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_icons.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../utils/snack_bar.dart';
import 'glass.dart';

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
class SosButton extends StatefulWidget {
  final Position? userLocation;

  const SosButton({super.key, required this.userLocation});

  static const String semanticLabel = 'SOS: call or message for help';
  static const double size = 60;

  @override
  State<SosButton> createState() => _SosButtonState();
}

class _SosButtonState extends State<SosButton>
    with SingleTickerProviderStateMixin {
  final _portal = OverlayPortalController();
  final _link = LayerLink();
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 360),
    reverseDuration: const Duration(milliseconds: 200),
  );

  bool get _opening =>
      _anim.status == AnimationStatus.forward ||
      _anim.status == AnimationStatus.completed;

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  void _toggle() {
    HapticFeedback.mediumImpact();
    if (_opening) {
      _close();
      return;
    }
    final still = MediaQuery.disableAnimationsOf(context);
    _anim.duration = still ? Duration.zero : const Duration(milliseconds: 360);
    _portal.show();
    _anim.forward();
  }

  Future<void> _close() async {
    await _anim.reverse();
    if (mounted) _portal.hide();
  }

  @override
  Widget build(BuildContext context) {
    final dark = context.watch<SettingsProvider>().darkMode;
    final List<(IconData, String, VoidCallback)> options = [
      (AppIcons.phone, 'Call my contact', _callContact),
      (
        AppIcons.chat,
        context.watch<SettingsProvider>().contactOnWhatsApp
            ? 'WhatsApp my location'
            : 'Text my location',
        _sendLocation,
      ),
      (AppIcons.sos, 'Call $emergencyNumber', () => _call(emergencyNumber)),
    ];
    return CompositedTransformTarget(
      link: _link,
      child: OverlayPortal(
        controller: _portal,
        overlayChildBuilder: (_) => Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                onTap: _close,
                child: FadeTransition(
                  opacity: _anim,
                  child: const ColoredBox(color: Color(0x47000000)),
                ),
              ),
            ),
            CompositedTransformFollower(
              link: _link,
              targetAnchor: Alignment.topRight,
              followerAnchor: Alignment.bottomRight,
              offset: const Offset(0, -AppSpacing.sm),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final (n, (icon, label, action)) in options.indexed)
                    _springIn(
                      options.length - 1 - n,
                      _option(dark, icon, label, () {
                        _close();
                        action();
                      }),
                    ),
                ],
              ),
            ),
            // The button again, above the dimming.
            CompositedTransformFollower(
              link: _link,
              child: _mainButton(open: true),
            ),
          ],
        ),
        child: _mainButton(open: false),
      ),
    );
  }

  /// [order] 0 is nearest the button.
  Widget _springIn(int order, Widget child) {
    final start = order * 0.18;
    final grow = CurvedAnimation(
      parent: _anim,
      curve: Interval(start, start + 0.64, curve: Curves.easeOutBack),
      reverseCurve: Curves.easeIn,
    );
    return FadeTransition(
      opacity: CurvedAnimation(
        parent: _anim,
        curve: Interval(start, start + 0.4),
      ),
      child: ScaleTransition(
        scale: grow,
        alignment: Alignment.centerRight,
        child: child,
      ),
    );
  }

  Widget _redGlass(double size, Widget child) => Container(
    width: size,
    height: size,
    decoration: const BoxDecoration(
      shape: BoxShape.circle,
      boxShadow: [
        BoxShadow(
          color: Color(0x33000000),
          blurRadius: 14,
          offset: Offset(0, 5),
        ),
      ],
    ),
    child: Glass(
      dark: context.watch<SettingsProvider>().darkMode,
      oval: true,
      tint: AppColors.danger.withValues(alpha: 0.86),
      child: Center(child: child),
    ),
  );

  Widget _mainButton({required bool open}) => Semantics(
    button: true,
    expanded: open,
    label: open ? 'Close SOS' : SosButton.semanticLabel,
    excludeSemantics: true,
    onTap: _toggle,
    child: GestureDetector(
      onTap: _toggle,
      child: _redGlass(
        SosButton.size,
        open
            ? RotationTransition(
                turns: Tween(begin: -0.25, end: 0.0).animate(_anim),
                child: const Icon(
                  AppIcons.close,
                  color: AppColors.onPrimary,
                  size: 28,
                ),
              )
            : Text(
                'SOS',
                style: AppTextStyles.label.copyWith(
                  color: AppColors.onPrimary,
                  fontWeight: FontWeight.w800,
                ),
              ),
      ),
    ),
  );

  Widget _option(bool dark, IconData icon, String label, VoidCallback onTap) =>
      Padding(
        padding: const EdgeInsets.only(bottom: AppSpacing.sm),
        child: Semantics(
          button: true,
          label: label,
          excludeSemantics: true,
          onTap: onTap,
          child: GestureDetector(
            onTap: onTap,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Glass(
                    dark: dark,
                    radius: AppRadius.small,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.sm,
                    ),
                    child: Text(
                      label,
                      style: AppTextStyles.label.copyWith(
                        color: AppColors.glassText(dark),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: _redGlass(
                    AppSizes.minTapTarget,
                    Icon(icon, color: AppColors.onPrimary, size: AppSizes.icon),
                  ),
                ),
              ],
            ),
          ),
        ),
      );

  String? _contact() {
    final contact = context.read<SettingsProvider>().emergencyContact;
    if (contact.isNotEmpty) return contact;
    openSnackBar(
      context,
      'Set an emergency contact in Settings first',
      AppColors.danger,
    );
    return null;
  }

  void _callContact() {
    final contact = _contact();
    if (contact != null) _call('+${rwandaNumber(contact)}');
  }

  Future<void> _call(String number) =>
      _launch(Uri.parse('tel:$number'), 'Phone');

  /// Falls back to SMS when the contact or this phone has no WhatsApp.
  Future<void> _sendLocation() async {
    final contact = _contact();
    final at = widget.userLocation;
    if (contact == null) return;
    if (at == null) {
      openSnackBar(context, 'Your location is not known yet', AppColors.danger);
      return;
    }
    final number = rwandaNumber(contact);
    final message =
        "Hey, might be in danger! \n \nMy location: \n"
        "https://www.google.com/maps/search/?api=1&query=${at.latitude},${at.longitude}";
    final settings = context.read<SettingsProvider>();
    var useWhatsApp = settings.contactOnWhatsApp;
    if (useWhatsApp && !await _hasWhatsApp()) {
      useWhatsApp = false;
      if (mounted) {
        openSnackBar(
          context,
          'WhatsApp is not on this phone, so a text message opens instead',
          AppColors.warning,
        );
      }
    }
    final text = Uri.encodeComponent(message);
    if (useWhatsApp) {
      await _launch(Uri.parse('https://wa.me/$number?text=$text'), 'WhatsApp');
    } else {
      // Spaces as %20, not +, which Messages would show as plus signs.
      await _launch(
        Uri(scheme: 'sms', path: '+$number', query: 'body=$text'),
        'Messages',
      );
    }
  }

  /// iOS lists "whatsapp" in Info.plist so this query is allowed.
  Future<bool> _hasWhatsApp() async {
    try {
      return await canLaunchUrl(Uri.parse('whatsapp://send'));
    } catch (_) {
      return false;
    }
  }

  Future<void> _launch(Uri url, String app) async {
    try {
      if (await launchUrl(url, mode: LaunchMode.externalApplication)) return;
    } catch (e) {
      debugPrint('Could not open $app: $e');
    }
    if (mounted) openSnackBar(context, 'Could not open $app', AppColors.danger);
  }
}
