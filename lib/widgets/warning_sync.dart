import 'package:material_ui/material_ui.dart';
import '../providers/map_provider.dart';
import '../theme/app_colors.dart';
import 'notification_manager.dart';

String _warningMessage(MapProvider mapProvider) {
  if (mapProvider.isInDangerZone) return "You are in a danger zone!";
  if (mapProvider.notifiedZoneIsPrediction) {
    return "You are close to a predicted danger zone";
  }
  return "You are close to a danger zone!";
}

void syncWarningBanner(BuildContext context, MapProvider mapProvider) {
  final warningMessage = _warningMessage(mapProvider);

  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mapProvider.isWarningActive && !NotificationManager.isShowing) {
      NotificationManager.show(
        context,
        message: warningMessage,
        color: AppColors.danger,
        onSnooze: () {
          mapProvider.snoozeAlert();
        },
        zoneId: mapProvider.notifiedZoneId,
      );
    } else if (!mapProvider.isWarningActive &&
        NotificationManager.isShowing) {
      NotificationManager.hide();
    }
  });
}
