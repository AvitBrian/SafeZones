import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../services/auth_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_icons.dart';
import '../theme/app_spacing.dart';

class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({super.key});

  /// The saved profile photo, else the sign-in account's photo; null when
  /// there is neither.
  static ImageProvider? photoOf(AuthService auth) {
    final saved = auth.userData?.profileImageUrl ?? '';
    final url = saved.isNotEmpty ? saved : auth.currentUser?.photoURL;
    return url == null ? null : NetworkImage(url);
  }

  @override
  Widget build(BuildContext context) {
    final photo = photoOf(context.watch<AuthService>());
    return CircleAvatar(
      radius: 12,
      backgroundColor: AppColors.primary,
      backgroundImage: photo,
      child: photo == null
          ? const Icon(
              AppIcons.person,
              color: AppColors.onPrimary,
              size: AppSizes.iconSmall,
            )
          : null,
    );
  }
}
