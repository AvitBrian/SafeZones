import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';

import '../theme/app_spacing.dart';

/// The website on a computer screen floats its panels over a full map;
/// phones and narrow windows keep the app's layout.
bool wideLayout(Size size) => kIsWeb && size.width >= AppSizes.wideLayoutWidth;
