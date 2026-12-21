import 'package:material_ui/material_ui.dart';

import '../widgets/readable_width.dart';

import 'package:provider/provider.dart';
import 'package:safezones/screens/auth_screen.dart';
import 'package:safezones/theme/app_colors.dart';
import 'package:safezones/theme/app_text_styles.dart';
import 'package:safezones/theme/app_spacing.dart';

import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import '../utils/next_screen.dart';
import '../providers/settings_provider.dart';
import '../widgets/profile_dialogs.dart';
import '../theme/app_icons.dart';
import '../widgets/page_title.dart';
import '../widgets/profile_avatar.dart';
import '../widgets/settings/settings_section.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthService>();
    final dark = context.watch<SettingsProvider>().darkMode;
    final user = authProvider.currentUser;
    final userData = authProvider.userData;
    final photo = ProfileAvatar.photoOf(authProvider);
    String userId = user?.uid ?? '';
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: pageAppBar(dark, title: 'Profile', settings: true),
      extendBodyBehindAppBar: true,
      body: SingleChildScrollView(
        child: ReadableWidth(
          child: Padding(
            padding: pagePadding(context),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const SizedBox(height: AppSpacing.lg),
                CircleAvatar(
                  radius: 50,
                  backgroundImage: photo,
                  child: photo == null
                      ? const Icon(AppIcons.person, size: 50)
                      : null,
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  userData?.username ?? user?.displayName ?? " ",
                  textAlign: TextAlign.center,
                  style: AppTextStyles.title.copyWith(
                    color: AppColors.heading(dark),
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  userData?.email ?? user?.email ?? " ",
                  textAlign: TextAlign.center,
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.subtext(dark),
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                Align(
                  alignment: Alignment.centerLeft,
                  child: SettingsHeader(title: 'Your details', darkMode: dark),
                ),
                SettingsCard(
                  darkMode: dark,
                  child: Column(
                    children: [
                      ListTile(
                        title: Text('Location', style: settingsTextStyle(dark)),
                        subtitle: Text(
                          userData?.location.isNotEmpty == true
                              ? userData!.location
                              : 'Not set',
                          style: settingsSubtextStyle(dark),
                        ),
                        trailing: Icon(
                          AppIcons.chevronRight,
                          size: AppSizes.iconSmall,
                          color: AppColors.accent(dark),
                        ),
                        onTap: () =>
                            showUpdateLocationDialog(context, authProvider),
                      ),
                      SettingsDivider(darkMode: dark),
                      ListTile(
                        title: Text(
                          'Flags you raised',
                          style: settingsTextStyle(dark),
                        ),
                        trailing: FutureBuilder<int>(
                          future: FirestoreService().countUserFlags(userId),
                          builder: (context, snapshot) => Text(
                            snapshot.hasData ? '${snapshot.data}' : '–',
                            style: AppTextStyles.title.copyWith(
                              color: AppColors.accent(dark),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xxl),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () => _signOut(context, authProvider),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.buttonFill(dark),
                      foregroundColor: AppColors.onButton(dark),
                      minimumSize: const Size.fromHeight(52),
                      textStyle: AppTextStyles.label,
                    ),
                    child: const Text("Sign Out"),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _signOut(BuildContext context, AuthService authProvider) async {
    authProvider.signOut();
    await Future.delayed(const Duration(milliseconds: 500));
    if (!context.mounted) return;
    nextScreenReplacement(
      context,
      const AuthScreen(),
      transition: ScreenTransition.fade,
    );
  }
}
