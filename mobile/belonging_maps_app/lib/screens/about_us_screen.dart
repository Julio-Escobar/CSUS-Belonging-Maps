import 'package:flutter/material.dart';
import '../constants/strings.dart';
import '../services/app_version.dart';
import '../widgets/hamburger_menu.dart';
import 'in_app_web_screen.dart';
import '../services/accessibility_theme.dart';

class AboutUsScreen extends StatelessWidget {
  /// Looks up the installed version (P1-322). Tests pass a fake.
  final AppVersionLoader versionLoader;

  const AboutUsScreen({
    super.key,
    this.versionLoader = loadInstalledAppVersion,
  });

  @override
  Widget build(BuildContext context) {
    final colors = AccessibilityColors.of(context);

    return HamburgerMenu(
      title: 'About Us',
      currentDestination: MenuDestination.aboutUs,
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Storymaps tip
            Container(
              key: const Key('aboutUsStorymapsTip'),
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: colors.cardBackground,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: colors.outline.withValues(alpha: 0.4),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.auto_stories_outlined, color: colors.primary),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      AppStrings.aboutStorymapsTip,
                      style: TextStyle(
                        fontSize: 15,
                        height: 1.5,
                        color: colors.primaryText,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // App logo / hero area
            Center(
              child: Column(
                children: [
                  Container(
                    width: 80,
                    height: 80,
                    decoration: BoxDecoration(
                      color: colors.primary,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Icon(
                      Icons.location_on,
                      color: colors.onPrimary,
                      size: 44,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Belonging Maps',
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                      color: colors.primaryText,
                    ),
                  ),
                  const SizedBox(height: 4),
                  _VersionText(loader: versionLoader),
                ],
              ),
            ),

            const SizedBox(height: 32),
            Divider(color: colors.outline.withValues(alpha: 0.4)),
            const SizedBox(height: 24),

            // About section
            const _SectionHeader(title: 'About'),
            const SizedBox(height: 12),
            Text(
              AppStrings.aboutDescription,
              style: TextStyle(
                fontSize: 15,
                height: 1.6,
                color: colors.primaryText,
              ),
            ),
            const SizedBox(height: 32),

            // Acknowledgements section
            const _SectionHeader(title: 'Acknowledgements'),
            const SizedBox(height: 12),
            Text(
              AppStrings.acknowledgementIntro,
              style: TextStyle(
                fontSize: 15,
                height: 1.6,
                color: colors.primaryText,
              ),
            ),

            const SizedBox(height: 24),

            // Privacy policy link (P1-259). Both app stores require it to be
            // reachable from inside the app.
            Center(
              child: TextButton.icon(
                key: const Key('aboutUsPrivacyPolicy'),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const InAppWebScreen(
                      title: 'Privacy Policy',
                      url: AppStrings.privacyPolicyUrl,
                    ),
                  ),
                ),
                icon: Icon(Icons.privacy_tip_outlined, color: colors.primary),
                label: Text(
                  'Privacy Policy',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: colors.primary,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Footer
            Center(
              child: Text(
                AppStrings.aboutStudentCredit,
                key: const Key('aboutUsStudentCredit'),
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: colors.primaryText,
                ),
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: 8),
            Center(
              child: Text(
                '© 2025 CSUS Belonging Maps. All rights reserved.',
                style: TextStyle(fontSize: 12, color: colors.secondaryText),
                textAlign: TextAlign.center,
              ),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}

/// Shows the installed version once it loads. The line keeps its height
/// while loading so the page doesn't jump, and an error just shows
/// "Version unavailable" instead of crashing the page (P1-322).
class _VersionText extends StatefulWidget {
  final AppVersionLoader loader;

  const _VersionText({required this.loader});

  @override
  State<_VersionText> createState() => _VersionTextState();
}

class _VersionTextState extends State<_VersionText> {
  late final Future<AppVersion> _version = widget.loader();

  @override
  Widget build(BuildContext context) {
    final colors = AccessibilityColors.of(context);

    return FutureBuilder<AppVersion>(
      future: _version,
      builder: (context, snapshot) {
        final String text;
        if (snapshot.hasData) {
          text = snapshot.data!.label;
        } else if (snapshot.hasError) {
          text = 'Version unavailable';
        } else {
          // Placeholder with the same height as the real line.
          text = 'Version';
        }
        return Text(
          text,
          key: const Key('aboutUsVersion'),
          style: TextStyle(fontSize: 14, color: colors.secondaryText),
        );
      },
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;

  const _SectionHeader({required this.title});

  @override
  Widget build(BuildContext context) {
    final colors = AccessibilityColors.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.bold,
            color: colors.primary,
          ),
        ),
        const SizedBox(height: 6),
        Container(
          width: 40,
          height: 3,
          decoration: BoxDecoration(
            color: const Color.fromARGB(255, 153, 144, 11),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
      ],
    );
  }
}
