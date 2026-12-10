import 'package:flutter/foundation.dart';

/// Also on in any build run with `--dart-define=DEV_TOOLS=true`.
const bool devToolsEnabled =
    kDebugMode || bool.fromEnvironment('DEV_TOOLS');
