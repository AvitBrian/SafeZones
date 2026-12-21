import 'package:audioplayers/audioplayers.dart';
import 'package:material_ui/material_ui.dart';

/// Plays the alert sound, remembers snoozed zones and tells the alert cards
/// which zone to light up.
class NotificationManager {
  static final ValueNotifier<String?> alertingZone = ValueNotifier(null);
  static VoidCallback? _snooze;
  static final Map<String, DateTime> _snoozedUntil = {};
  static const Duration _snoozeFor = Duration(minutes: 3);
  static final AudioPlayer _audioPlayer = AudioPlayer();

  static bool get isShowing => alertingZone.value != null;

  static void snooze() {
    _snooze?.call();
  }

  static void show({
    required String zoneId,
    required bool sound,
    VoidCallback? onSnooze,
  }) {
    final until = _snoozedUntil[zoneId];
    if (until != null && DateTime.now().isBefore(until)) return;
    _snoozedUntil.remove(zoneId);

    alertingZone.value = zoneId;
    if (sound) {
      _audioPlayer.setReleaseMode(ReleaseMode.loop);
      _audioPlayer.play(AssetSource('sounds/beep.mp3'));
    }

    _snooze = () {
      hide();
      _snoozedUntil[zoneId] = DateTime.now().add(_snoozeFor);
      onSnooze?.call();
    };
  }

  static void stopSound() => _audioPlayer.stop();

  static void hide() {
    stopSound();
    alertingZone.value = null;
  }
}
