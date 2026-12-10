import 'package:material_ui/material_ui.dart';
import '../providers/map_provider.dart';
import '../theme/app_colors.dart';
import 'notification_manager.dart';

void syncWarningBanner(BuildContext context, MapProvider mapProvider) {
  final warningMessage = mapProvider.isInDangerZone
      ? "You are in a danger zone!"
      : mapProvider.notifiedZoneIsPrediction
          ? "You are close to a predicted danger zone"
          : "You are close to a danger zone!";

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
