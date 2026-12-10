import 'package:material_ui/material_ui.dart';
import '../theme/app_colors.dart';
import '../theme/app_icons.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../pages/settings_page.dart';
import '../utils/next_screen.dart';
import 'glass.dart';

const double pageBarHeight = 64;

/// Starts the content below the glass bar; it still scrolls under it.
/// viewPadding, unlike padding, is the same inside and outside the Scaffold.
EdgeInsets pagePadding(BuildContext context) => EdgeInsets.fromLTRB(
    AppSpacing.page,
    MediaQuery.viewPaddingOf(context).top + pageBarHeight + AppSpacing.md,
    AppSpacing.page,
    AppSpacing.xl);

/// Glass like the map's bars; pages scroll under it.
PreferredSizeWidget pageAppBar(bool dark,
        {required String title, bool settings = false}) =>
    AppBar(
      toolbarHeight: pageBarHeight,
      title: Semantics(
        header: true,
        child: Text(title,
            style: AppTextStyles.title.copyWith(color: AppColors.heading(dark))),
      ),
      centerTitle: true,
      backgroundColor: Colors.transparent,
      flexibleSpace: Glass(
          dark: dark, radius: BorderRadius.zero, child: const SizedBox.expand()),
      foregroundColor: AppColors.glassText(dark),
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      elevation: 0,
      automaticallyImplyLeading: false,
      leading: const _BackChevron(),
      actions: [if (settings) const _SettingsButton()],
    );

class _SettingsButton extends StatelessWidget {
  const _SettingsButton();

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: 'Settings',
        icon: const Icon(AppIcons.settings),
        onPressed: () => nextScreen(context, const SettingsPage()),
      );
}

class _BackChevron extends StatelessWidget {
  const _BackChevron();

  @override
  Widget build(BuildContext context) {
    if (!(ModalRoute.of(context)?.canPop ?? false)) return const SizedBox();
    return IconButton(
      tooltip: 'Back',
      icon: const Icon(AppIcons.back),
      onPressed: () => Navigator.maybePop(context),
    );
  }
}
