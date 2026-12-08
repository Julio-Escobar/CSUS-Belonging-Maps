import 'package:belonging_maps_app/screens/accessibility_settings_screen.dart';
import 'package:belonging_maps_app/screens/scholarships_screen.dart';
import 'package:belonging_maps_app/screens/campus_maps_screen.dart';
import 'package:belonging_maps_app/screens/community_maps_directory.dart';
import 'package:belonging_maps_app/screens/announcements_screen.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:arcgis_maps/arcgis_maps.dart';
import 'services/accessibility_settings.dart';
import 'services/accessibility_theme.dart';
import 'services/auth_service.dart';
import 'screens/welcome_screen.dart';
import 'screens/about_us_screen.dart';
import 'screens/favorites_screen.dart';

const String _arcGisApiKeyDefine = String.fromEnvironment('ARCGIS_API_KEY');
const String _arcGisLicenseKeyDefine = String.fromEnvironment(
  'ARCGIS_LICENSE_KEY',
);

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // .env isn't bundled anymore (keys come from --dart-define), so a missing
  // file has to be fine. Without isOptional this throws and the app sits on
  // the splash screen forever.
  await dotenv.load(isOptional: true);

  final definedApiKey = _arcGisApiKeyDefine.trim();
  final apiKey = definedApiKey.isNotEmpty
      ? definedApiKey
      : (dotenv.env['ARCGIS_API_KEY']?.trim() ?? '');
  ArcGISEnvironment.apiKey = apiKey;

  final definedLicenseKey = _arcGisLicenseKeyDefine.trim();
  final licenseKey = definedLicenseKey.isNotEmpty
      ? definedLicenseKey
      : (dotenv.env['ARCGIS_LICENSE_KEY']?.trim() ?? '');
  if (licenseKey.isNotEmpty) {
    ArcGISEnvironment.setLicenseUsingKey(licenseKey);
  }

  final accessibilitySettings = await AccessibilitySettingsController.load();

  // Restore a saved admin login so the admin controls show right away (P1-216).
  await AuthService.loadLogin();

  runApp(BelongingMapsApp(settings: accessibilitySettings));
}

class BelongingMapsApp extends StatelessWidget {
  final AccessibilitySettingsController settings;

  const BelongingMapsApp({super.key, required this.settings});

  @override
  Widget build(BuildContext context) {
    // detect path for web
    final uri = kIsWeb ? Uri.base : Uri(path: '/');
    String initial = uri.path;
    if (initial == '/' || initial.isEmpty) {
      // if using hash routing (default for Flutter web) the fragment may hold the route
      if (uri.fragment.isNotEmpty) initial = uri.fragment;
    }
    if (initial.isEmpty) initial = '/';

    return AccessibilitySettingsScope(
      controller: settings,
      child: AnimatedBuilder(
        animation: settings,
        builder: (context, _) => MaterialApp(
          title: 'Belonging Maps',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(
            colorSafePalette: settings.colorSafePalette,
            highContrast: settings.highContrastFallback,
          ),
          highContrastTheme: AppTheme.light(
            colorSafePalette: settings.colorSafePalette,
            highContrast: true,
          ),
          darkTheme: AppTheme.dark(
            colorSafePalette: settings.colorSafePalette,
            highContrast: settings.highContrastFallback,
          ),
          highContrastDarkTheme: AppTheme.dark(
            colorSafePalette: settings.colorSafePalette,
            highContrast: true,
          ),
          themeMode: ThemeMode.system,
          initialRoute: initial,
          routes: {
            '/': (context) => const WelcomeScreen(),
            '/welcome': (context) => const WelcomeScreen(),
            '/campus': (context) => const CampusMapsScreen(),
            '/community': (context) => const CommunityMapsDirectory(),
            '/opportunities': (context) => const ScholarshipsScreen(),
            '/opportunites': (context) => const ScholarshipsScreen(),
            'opportunites': (context) => const ScholarshipsScreen(),
            '/scholarships': (context) => const ScholarshipsScreen(),
            '/announcements': (context) => const AnnouncementsScreen(),
            '/favorites': (context) => const FavoritesScreen(),
            '/accessibility-settings': (context) =>
                const AccessibilitySettingsScreen(),
            '/about': (context) => const AboutUsScreen(),
          },
        ),
      ),
    );
  }
}
