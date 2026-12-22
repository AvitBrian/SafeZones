import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';

import '../theme/app_theme.dart';

/// Dialogs use the dark theme in both modes, like the glass bars.
Future<T?> showAppDialog<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  bool dismissible = true,
}) => showDialog<T>(
  context: context,
  barrierDismissible: dismissible,
  builder: (context) {
    final dialog = Theme(
      data: AppTheme.chrome(Theme.of(context)),
      child: Builder(builder: builder),
    );
    if (!kIsWeb) return dialog;
    // The map would also take the dialog's clicks. The interceptor covers the
    // screen, so the clear barrier under the dialog takes the clicks outside.
    return PointerInterceptor(
      child: Stack(
        children: [
          ModalBarrier(dismissible: dismissible),
          dialog,
        ],
      ),
    );
  },
);
