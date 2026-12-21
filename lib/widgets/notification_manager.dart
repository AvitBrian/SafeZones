import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safezones/providers/settings_provider.dart';
import 'package:safezones/theme/app_colors.dart';

/// Plays the alert sound, remembers snoozed zones and tells the alert cards
/// which zone to light up.
class NotificationManager {
  static final ValueNotifier<String?> alertingZone = ValueNotifier(null);
  static VoidCallback? _snooze;
  static Timer? _snoozeTimer;
  static final Map<String, DateTime> _snoozedNotifications = {};
  static const int _snoozeMinutes = 3;
  static final AudioPlayer _audioPlayer = AudioPlayer();

  static bool get isShowing => alertingZone.value != null;

  static void snooze() {
    _snooze?.call();
  }

  static void show(
    BuildContext context, {
    required String message,
    Color color = AppColors.danger,
    required String zoneId,
    VoidCallback? onSnooze,
  }) {
    if (_snoozedNotifications.containsKey(zoneId)) {
      DateTime snoozeEndTime = _snoozedNotifications[zoneId]!;
      if (DateTime.now().isBefore(snoozeEndTime)) {
        return;
      } else {
        _snoozedNotifications.remove(zoneId);
      }
    }

    _audioPlayer.stop();
    alertingZone.value = zoneId;

    if (SettingsProvider().soundAlertsEnabled) {
      _audioPlayer.play(AssetSource('sounds/beep.mp3'));
      _audioPlayer.setReleaseMode(ReleaseMode.loop);
    }

    void snoozeAction() {
      _audioPlayer.stop();
      hide();

      _snoozedNotifications[zoneId] = DateTime.now().add(
        const Duration(minutes: _snoozeMinutes),
      );

      _snoozeTimer?.cancel();
      _snoozeTimer = Timer(const Duration(minutes: _snoozeMinutes), () {
        if (_snoozedNotifications.containsKey(zoneId)) {
          _snoozedNotifications.remove(zoneId);
        }
      });

      onSnooze?.call();
    }

    _snooze = snoozeAction;
  }

  static void hide() {
    _audioPlayer.stop();
    alertingZone.value = null;
  }

  static void dispose() {
    hide();
    _snoozeTimer?.cancel();
    _snoozedNotifications.clear();
    _audioPlayer.dispose();
  }
}
