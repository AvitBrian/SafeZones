import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart'
    show kIsWeb, LicenseEntryWithLineBreaks, LicenseRegistry;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:flutter/rendering.dart';
import 'package:provider/provider.dart';
import 'package:safezones/providers/map_provider.dart';
import 'package:safezones/services/auth_service.dart';
import 'package:safezones/providers/connection_provider.dart';
import 'package:safezones/providers/settings_provider.dart';
import 'package:safezones/screens/auth_screen.dart';
import 'package:safezones/screens/map_screen.dart';
import 'package:safezones/screens/onboarding_screen.dart';
import 'package:safezones/theme/app_theme.dart';

import 'utils/route_observer.dart';
import 'widgets/glass_backdrop.dart';

import 'package:safezones/providers/dev_settings.dart';
import 'package:safezones/utils/app_config.dart';

void main() async {
  debugPaintSizeEnabled = false;
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    final licence = await rootBundle.loadString('assets/fonts/OFL.txt');
    yield LicenseEntryWithLineBreaks(['AtkinsonHyperlegibleNext'], licence);
    final icons = await rootBundle.loadString(
      'assets/fonts/PHOSPHOR_LICENSE.txt',
    );
    yield LicenseEntryWithLineBreaks(['Phosphor Icons'], icons);
  });
  await Firebase.initializeApp(
    options: kIsWeb ? AppConfig.firebaseWebOptions : null,
  );
  // Before the first frame, so the glass bars don't flash.
  await LiquidGlassWidgets.initialize();

  final mapProvider = MapProvider();
  // So a saved test location is used from the start.
  final devSettings = DevSettings();
  await devSettings.loaded;

  runApp(
    LiquidGlassWidgets.wrap(
      brightnessResolver: Theme.maybeBrightnessOf,
      child: MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => AuthService()),
          ChangeNotifierProvider(create: (_) => ConnectionProvider()),
          ChangeNotifierProvider(create: (_) => mapProvider),
          ChangeNotifierProvider(create: (_) => SettingsProvider()),
          ChangeNotifierProvider.value(value: devSettings),
        ],
        child: const MyApp(),
      ),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    final darkMode = context.watch<SettingsProvider>().darkMode;
    return MaterialApp(
      title: 'SafeZones',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: AppTheme.modeFor(darkMode),
      home: const AuthWrapper(),
      navigatorObservers: [routeObserver],
      // Lets packages still built on package:flutter/material.dart see the theme.
      builder: (context, child) =>
          // ignore: deprecated_member_use
          MaterialUiCompatibilityBridge(child: GlassBackdrop(child: child!)),
    );
  }
}

class AuthWrapper extends StatefulWidget {
  const AuthWrapper({super.key});

  @override
  State<AuthWrapper> createState() => _AuthWrapperState();
}

class _AuthWrapperState extends State<AuthWrapper> {
  final Future<bool> _seenOnboarding = OnboardingScreen.seen();
  bool _finishedOnboarding = false;

  @override
  Widget build(BuildContext context) {
    final authService = Provider.of<AuthService>(context);
    if (authService.isSignedIn) return const MapScreen();

    return FutureBuilder<bool>(
      future: _seenOnboarding,
      builder: (context, seen) {
        if (!seen.hasData) {
          return ColoredBox(color: Theme.of(context).scaffoldBackgroundColor);
        }
        if (seen.data! || _finishedOnboarding) return const AuthScreen();
        return OnboardingScreen(
          onFinished: () => setState(() => _finishedOnboarding = true),
        );
      },
    );
  }
}
