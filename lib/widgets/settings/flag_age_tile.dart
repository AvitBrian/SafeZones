import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../providers/settings_provider.dart';
import '../../theme/app_colors.dart';
import 'settings_section.dart';

/// Older flags stay in the database; the prediction model still learns from them.
class FlagAgeTile extends StatelessWidget {
  const FlagAgeTile({super.key});

  static String label(int days) => days == 7 ? 'Past week' : 'Past month';

  @override
  Widget build(BuildContext context) {
    final settings = Provider.of<SettingsProvider>(context);
    final style = settingsTextStyle(settings.darkMode);
    return RadioGroup<int>(
      groupValue: settings.flagMaxAgeDays,
      onChanged: (value) {
        if (value != null) settings.setFlagMaxAgeDays(value);
      },
      child: Column(
        children: [
          for (final days in SettingsProvider.flagAgeChoices)
            RadioListTile<int>(
              title: Text(label(days), style: style),
              value: days,
              activeColor: AppColors.accent(settings.darkMode),
            ),
        ],
      ),
    );
  }
}
