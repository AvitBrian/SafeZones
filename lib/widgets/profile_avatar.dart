import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import '../services/auth_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_icons.dart';

class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({super.key});

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthService>();
    final user = authProvider.currentUser;
    final userData = authProvider.userData;

    return CircleAvatar(
      radius: 12,
      backgroundColor: AppColors.primary,
      backgroundImage: userData?.profileImageUrl != null
          ? NetworkImage(userData!.profileImageUrl)
          : user?.photoURL != null
              ? NetworkImage(user!.photoURL!)
              : null,
      child: userData?.profileImageUrl == null &&
              user?.photoURL == null
          ? const Icon(AppIcons.person, color: AppColors.onPrimary, size: 16)
          : null,
    );
  }
}
