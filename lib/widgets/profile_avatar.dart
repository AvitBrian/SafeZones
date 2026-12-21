import 'package:flutter/painting.dart' show ImageProvider;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../services/auth_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_icons.dart';

class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({super.key});

  /// The saved profile photo, else the sign-in account's photo; null when
  /// there is neither.
  static ImageProvider? photoOf(AuthService auth) {
    final userData = auth.userData;
    final photoUrl = auth.currentUser?.photoURL;
    if (userData?.profileImageUrl != null) {
      return NetworkImage(userData!.profileImageUrl);
    }
    if (photoUrl != null) return NetworkImage(photoUrl);
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final photo = photoOf(context.watch<AuthService>());
    return CircleAvatar(
      radius: 12,
      backgroundColor: AppColors.primary,
      backgroundImage: photo,
      child: photo == null
          ? const Icon(AppIcons.person, color: AppColors.onPrimary, size: 16)
          : null,
    );
  }
}
