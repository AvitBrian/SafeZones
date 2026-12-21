import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../utils/constants.dart';
import '../theme/app_text_styles.dart';
import '../widgets/readable_width.dart';

import 'package:safezones/theme/app_spacing.dart';

class TermsSheet {
  static Future<void> show(BuildContext context) async {
    try {
      final content = await rootBundle.loadString(
        'assets/texts/terms_conditions.txt',
      );
      if (!context.mounted) return;

      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (context) => DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.6,
          minChildSize: 0.4,
          maxChildSize: 0.9,
          builder: (context, scrollController) {
            return Container(
              decoration: BoxDecoration(
                color: MyConstants.primaryColor.withValues(alpha: 0.95),
                borderRadius: AppRadius.sheet,
              ),
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.white54,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                  const SizedBox(height: 15),
                  Text(
                    'Terms & Conditions',
                    style: AppTextStyles.titleLarge.copyWith(
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 15),
                  Expanded(
                    child: SingleChildScrollView(
                      controller: scrollController,
                      child: ReadableWidth(
                        child: Text(
                          content,
                          style: AppTextStyles.bodySmall.copyWith(
                            color: Colors.white70,
                            height: 1.55,
                          ),
                        ),
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text(
                      'Close',
                      style: TextStyle(color: Colors.white),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      );
    } catch (e) {
      debugPrint('Error loading terms: $e');
    }
  }
}
