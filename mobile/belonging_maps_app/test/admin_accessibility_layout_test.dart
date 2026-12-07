import 'package:belonging_maps_app/models/forum_post.dart';
import 'package:belonging_maps_app/screens/announcements_screen.dart';
import 'package:belonging_maps_app/screens/forums_screen.dart';
import 'package:belonging_maps_app/screens/scholarships_screen.dart';
import 'package:belonging_maps_app/screens/organization_resources_screen.dart';
import 'package:belonging_maps_app/screens/surveys_screen.dart';
import 'package:belonging_maps_app/services/accessibility_settings.dart';
import 'package:belonging_maps_app/services/accessibility_theme.dart';
import 'package:belonging_maps_app/services/auth_service.dart';
import 'package:belonging_maps_app/widgets/hamburger_menu.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/fake_api.dart';
import 'helpers/fake_community_resources_api.dart';
import 'helpers/fake_organization_resources_api.dart';
import 'helpers/semantics_finders.dart';

void main() {
  setUpAll(loadTestEnv);
  setUp(useFakeCommunityResourcesApi);

  final screens = <_AdminScreenCase>[
    _AdminScreenCase(
      name: 'Scholarships',
      build: () => ScholarshipsScreen(client: fakeApiClient()),
      action: () => find.byTooltip('Add scholarship'),
      dialogTitle: 'Add Scholarship',
      addLink: true,
    ),
    _AdminScreenCase(
      name: 'Surveys',
      build: () => SurveysScreen(client: fakeApiClient()),
      action: () => find.byTooltip('Add survey'),
      dialogTitle: 'Add Survey',
    ),
    _AdminScreenCase(
      name: 'Announcements',
      build: () => const AnnouncementsScreen(),
      action: () => find.byTooltip('Add resource'),
      dialogTitle: 'Add Resource',
    ),
    _AdminScreenCase(
      name: 'Organization Resources',
      build: () => OrganizationResourcesScreen(
        client: fakeOrganizationResourcesClient(),
      ),
      action: () => find.byTooltip('Add resource'),
      dialogTitle: 'Add Resource',
    ),
    _AdminScreenCase(
      name: 'Forums',
      build: () => ForumsScreen(
        posts: [
          ForumPost(
            title: 'A long forum title that should wrap on a narrow phone',
            author: 'A community member with a long display name',
            postedAt: DateTime(2026, 10, 10, 12),
            bodyPreview:
                'This forum post has enough text to check that the card grows and the content remains readable at a larger text size.',
          ),
        ],
      ),
      action: () => find.byTooltip(
        'Delete A long forum title that should wrap on a narrow phone',
      ),
      dialogTitle: 'Delete this post?',
      isConfirmation: true,
    ),
  ];

  for (final screen in screens) {
    testWidgets(
      '${screen.name} stays usable with 200% text on a narrow screen',
      (tester) async {
        AuthService.isAdmin = true;
        addTearDown(() => AuthService.isAdmin = false);
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        await _pumpAdminScreen(tester, screen.build());

        expect(find.byType(Card), findsWidgets);
        expect(find.byType(ListView), findsWidgets);
        final cardFinder = find.byType(Card).first;
        final card = tester.widget<Card>(cardFinder);
        final theme = Theme.of(tester.element(cardFinder));
        final colors = AccessibilityColors.of(tester.element(cardFinder));
        expect(card.color ?? theme.cardTheme.color, colors.cardBackground);
        expect(tester.takeException(), isNull, reason: screen.name);

        final action = screen.action();
        await _tapAction(tester, action);
        await tester.pumpAndSettle();

        expect(find.text(screen.dialogTitle), findsOneWidget);
        if (screen.isConfirmation) {
          expect(find.text('Delete'), findsOneWidget);
        } else {
          expect(find.byType(TextFormField), findsWidgets);
        }

        if (screen.addLink) {
          final addLink = find.text('Add Link');
          await tester.scrollUntilVisible(
            addLink,
            120,
            scrollable: find.byType(Scrollable).last,
          );
          await tester.tap(addLink);
          await tester.pumpAndSettle();
        }

        expect(tester.takeException(), isNull, reason: screen.name);
      },
    );
  }

  final editScreens = <_EditScreenCase>[
    _EditScreenCase(
      name: 'Scholarships',
      build: () => ScholarshipsScreen(client: fakeApiClient()),
      action: () => find.byTooltip('Edit SOMOS Scholarships'),
      dialogTitle: 'Edit Scholarship',
    ),
    _EditScreenCase(
      name: 'Surveys',
      build: () => SurveysScreen(client: fakeApiClient()),
      action: () => find.byTooltip('Edit Feedback Survey'),
      dialogTitle: 'Edit Survey',
    ),
    _EditScreenCase(
      name: 'Announcements',
      build: () => const AnnouncementsScreen(),
      action: () => find.byTooltip('Edit Childcare Services'),
      dialogTitle: 'Edit Resource',
    ),
    _EditScreenCase(
      name: 'Organization Resources',
      build: () => OrganizationResourcesScreen(
        client: fakeOrganizationResourcesClient(),
      ),
      action: () => find.byTooltip('Edit SOMOS Student Organization'),
      dialogTitle: 'Edit Resource',
    ),
  ];

  for (final screen in editScreens) {
    testWidgets('${screen.name} edit form stays usable with 200% text', (
      tester,
    ) async {
      AuthService.isAdmin = true;
      addTearDown(() => AuthService.isAdmin = false);
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await _pumpAdminScreen(tester, screen.build());
      final action = screen.action();
      await _tapAction(tester, action);
      await tester.pumpAndSettle();

      expect(find.text(screen.dialogTitle), findsOneWidget);
      expect(find.byType(TextFormField), findsWidgets);
      expect(tester.takeException(), isNull, reason: screen.name);
    });
  }

  final detailsScreens = <_DetailsScreenCase>[
    _DetailsScreenCase(
      name: 'Scholarships',
      build: () => ScholarshipsScreen(client: fakeApiClient()),
      semanticLabel: RegExp('^SOMOS Scholarships\\.'),
      details: 'Tap a scholarship to visit its website',
    ),
    _DetailsScreenCase(
      name: 'Announcements',
      build: () => const AnnouncementsScreen(),
      semanticLabel: RegExp('^View information for Childcare Services'),
      details: 'Resource information',
    ),
    _DetailsScreenCase(
      name: 'Organization Resources',
      build: () => OrganizationResourcesScreen(
        client: fakeOrganizationResourcesClient(),
      ),
      semanticLabel: RegExp('^View information for SOMOS Student Organization'),
      details: 'Resource information',
    ),
  ];

  for (final screen in detailsScreens) {
    testWidgets('${screen.name} details stay usable with 200% text', (
      tester,
    ) async {
      AuthService.isAdmin = true;
      addTearDown(() => AuthService.isAdmin = false);
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await _pumpAdminScreen(tester, screen.build());
      final semantics = tester.ensureSemantics();
      tester.semantics.tap(semanticTapByLabel(screen.semanticLabel));
      semantics.dispose();
      await tester.pumpAndSettle();

      expect(find.text(screen.details), findsOneWidget);
      expect(tester.takeException(), isNull, reason: screen.name);
    });
  }

  test('the app theme gives high contrast to cards, dialogs, and messages', () {
    final colors = AccessibilityColors.forSettings(
      colorSafePalette: true,
      highContrast: true,
    );
    final theme = AppTheme.light(colorSafePalette: true, highContrast: true);
    final cardShape = theme.cardTheme.shape! as RoundedRectangleBorder;

    expect(theme.cardTheme.color, colors.cardBackground);
    expect(cardShape.side.color, colors.outline);
    expect(theme.dialogTheme.backgroundColor, colors.cardBackground);
    expect(theme.snackBarTheme.backgroundColor, colors.primaryText);
    expect(theme.snackBarTheme.contentTextStyle?.color, colors.cardBackground);
    expect(
      theme.elevatedButtonTheme.style?.backgroundColor?.resolve({}),
      colors.primary,
    );
  });

  testWidgets('delete confirmations use the selected destructive color', (
    tester,
  ) async {
    final deleteScreens = <_DeleteScreenCase>[
      _DeleteScreenCase(
        build: () => ScholarshipsScreen(client: fakeApiClient()),
        action: () => find.byTooltip('Delete SOMOS Scholarships'),
      ),
      _DeleteScreenCase(
        build: () => SurveysScreen(client: fakeApiClient()),
        action: () => find.byTooltip('Delete Feedback Survey'),
      ),
      _DeleteScreenCase(
        build: () => const AnnouncementsScreen(),
        action: () => find.byTooltip('Delete Childcare Services'),
      ),
      _DeleteScreenCase(
        build: () => OrganizationResourcesScreen(
          client: fakeOrganizationResourcesClient(),
        ),
        action: () => find.byTooltip('Delete SOMOS Student Organization'),
      ),
      _DeleteScreenCase(
        build: () => ForumsScreen(
          posts: [
            ForumPost(
              title: 'A forum post',
              author: 'A community member',
              postedAt: DateTime(2026, 10, 10),
              bodyPreview: 'A post to test its delete confirmation.',
            ),
          ],
        ),
        action: () => find.byTooltip('Delete A forum post'),
      ),
    ];

    AuthService.isAdmin = true;
    addTearDown(() => AuthService.isAdmin = false);
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    for (final screen in deleteScreens) {
      await _pumpAdminScreen(tester, screen.build());
      final action = screen.action();
      await _tapAction(tester, action);
      await tester.pumpAndSettle();

      final deleteButton = tester.widget<ElevatedButton>(
        find.widgetWithText(ElevatedButton, 'Delete'),
      );
      final colors = AccessibilityColors.of(
        tester.element(find.byType(AlertDialog).last),
      );
      expect(
        deleteButton.style?.backgroundColor?.resolve({}),
        colors.destructive,
      );

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('the admin title fits at 200% text on a narrow screen', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(colorSafePalette: true, highContrast: true),
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 640),
            textScaler: TextScaler.linear(2),
          ),
          child: const HamburgerMenu(
            title: 'Community Resources',
            body: SizedBox.expand(),
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
  });

  testWidgets('the admin navigation menu removes motion when requested', (
    tester,
  ) async {
    AuthService.isAdmin = true;
    addTearDown(() => AuthService.isAdmin = false);

    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: const HamburgerMenu(body: SizedBox.expand()),
        ),
      ),
    );

    await tester.tap(find.byTooltip('Open navigation menu'));
    await tester.pump();

    expect(
      tester
          .widget<AnimatedPositioned>(find.byType(AnimatedPositioned))
          .duration,
      Duration.zero,
    );
    expect(
      tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity)).duration,
      Duration.zero,
    );
  });
}

Future<void> _pumpAdminScreen(WidgetTester tester, Widget screen) async {
  SharedPreferences.setMockInitialValues({});
  final preferences = await SharedPreferences.getInstance();
  final settings = AccessibilitySettingsController(preferences);

  await tester.pumpWidget(
    AccessibilitySettingsScope(
      controller: settings,
      child: MaterialApp(
        theme: AppTheme.light(colorSafePalette: true, highContrast: true),
        home: MediaQuery(
          data: const MediaQueryData(
            size: Size(320, 640),
            textScaler: TextScaler.linear(2),
            highContrast: true,
          ),
          child: screen,
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tapAction(WidgetTester tester, Finder target) async {
  // At 200% text some buttons start below the fold (Surveys has the contact
  // card on top), so scroll the list until the button is built.
  if (target.evaluate().isEmpty) {
    await tester.dragUntilVisible(
      target,
      find.byType(Scrollable).first,
      const Offset(0, -200),
    );
    await tester.pumpAndSettle();
  }
  final iconButton = find.ancestor(
    of: target,
    matching: find.byType(IconButton),
  );
  final control = iconButton.evaluate().isEmpty ? target : iconButton;

  if (iconButton.evaluate().isNotEmpty) {
    final tooltip = tester.widget<IconButton>(iconButton).tooltip;
    if (tooltip != null) {
      final semantics = tester.ensureSemantics();
      tester.semantics.tap(semanticTapByTooltip(tooltip));
      semantics.dispose();
      return;
    }
  }

  await tester.tap(control);
}

class _AdminScreenCase {
  const _AdminScreenCase({
    required this.name,
    required this.build,
    required this.action,
    required this.dialogTitle,
    this.addLink = false,
    this.isConfirmation = false,
  });

  final String name;
  final Widget Function() build;
  final Finder Function() action;
  final String dialogTitle;
  final bool addLink;
  final bool isConfirmation;
}

class _DeleteScreenCase {
  const _DeleteScreenCase({required this.build, required this.action});

  final Widget Function() build;
  final Finder Function() action;
}

class _EditScreenCase {
  const _EditScreenCase({
    required this.name,
    required this.build,
    required this.action,
    required this.dialogTitle,
  });

  final String name;
  final Widget Function() build;
  final Finder Function() action;
  final String dialogTitle;
}

class _DetailsScreenCase {
  const _DetailsScreenCase({
    required this.name,
    required this.build,
    required this.semanticLabel,
    required this.details,
  });

  final String name;
  final Widget Function() build;
  final Pattern semanticLabel;
  final String details;
}
