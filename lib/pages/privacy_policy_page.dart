import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../theme/app_text_styles.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../widgets/page_title.dart';
import '../widgets/readable_width.dart';

class PrivacyPolicyPage extends StatelessWidget {
  const PrivacyPolicyPage({super.key});

  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: pageAppBar(dark, title: 'Privacy Policy'),
      extendBodyBehindAppBar: true,
      body: FutureBuilder<String>(
        future: rootBundle.loadString('assets/texts/privacy_policy.txt'),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return const Center(child: Text('Failed to load privacy policy'));
          }

          return SingleChildScrollView(
            padding: pagePadding(context),
            child: ReadableWidth(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: AppSpacing.lg),
                  Text(
                    snapshot.data ?? 'No privacy policy available',
                    style: AppTextStyles.body.copyWith(
                      height: 1.6,
                      color: AppColors.text(dark),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
