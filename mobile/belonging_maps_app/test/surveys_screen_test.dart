import 'dart:convert';

import 'package:belonging_maps_app/constants/strings.dart';
import 'package:belonging_maps_app/screens/surveys_screen.dart';
import 'package:belonging_maps_app/services/accessibility_settings.dart';
import 'package:belonging_maps_app/services/accessibility_theme.dart';
import 'package:belonging_maps_app/services/auth_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher_platform_interface/link.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

import 'helpers/semantics_finders.dart';

class _RecordingUrlLauncher extends UrlLauncherPlatform {
  final List<String> launchedUrls = [];

  @override
  LinkDelegate? get linkDelegate => null;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    launchedUrls.add(url);
    return true;
  }
}

Future<void> _pumpSurveys(WidgetTester tester, {http.Client? client}) async {
  dotenv.loadFromString(envString: 'API_BASE_URL=http://example.test:5162');
  SharedPreferences.setMockInitialValues({});
  final preferences = await SharedPreferences.getInstance();
  final controller = AccessibilitySettingsController(preferences);

  await tester.pumpWidget(
    AccessibilitySettingsScope(
      controller: controller,
      child: MaterialApp(
        theme: AppTheme.light(colorSafePalette: false, highContrast: false),
        home: SurveysScreen(client: client ?? _surveysClient()),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

http.Client _surveysClient({
  int getStatus = 200,
  int deleteStatus = 200,
  void Function(http.Request request)? onRequest,
}) {
  const surveys = [
    {
      'id': 1,
      'title': 'Feedback Survey',
      'description': 'Tell us how the Belonging Maps app is working for you.',
      'link': 'https://example.com/feedback',
    },
    {
      'id': 2,
      'title': 'What is Missing Survey',
      'description':
          'Let us know about places, organizations, or resources we should add.',
      'link': 'https://example.com/missing',
    },
  ];

  return MockClient((request) async {
    onRequest?.call(request);
    if (request.method == 'GET') {
      return http.Response(jsonEncode(surveys), getStatus);
    }
    if (request.method == 'DELETE') return http.Response('', deleteStatus);

    final body = Map<String, dynamic>.from(jsonDecode(request.body) as Map);
    body['id'] = request.method == 'POST'
        ? 99
        : int.parse(request.url.pathSegments.last);
    return http.Response(jsonEncode(body), 200);
  });
}

void main() {
  late UrlLauncherPlatform originalLauncher;
  late _RecordingUrlLauncher launcher;

  setUp(() {
    originalLauncher = UrlLauncherPlatform.instance;
    launcher = _RecordingUrlLauncher();
    UrlLauncherPlatform.instance = launcher;
  });

  tearDown(() {
    UrlLauncherPlatform.instance = originalLauncher;
    AuthService.isAdmin = false;
    AuthService.token = null;
  });

  testWidgets('empty survey API shows and opens all nine sponsor links', (
    tester,
  ) async {
    final emptyClient = MockClient((_) async => http.Response('[]', 200));
    await _pumpSurveys(tester, client: emptyClient);

    const surveys = <(String, String)>[
      ('SOMOS Sac State', AppStrings.somosSacStateSurveyUrl),
      ('SOMOS Sac Community', AppStrings.somosSacCommunitySurveyUrl),
      ('UMMAH Sac State', AppStrings.ummahSacStateSurveyUrl),
      ('UMMAH Sac Community', AppStrings.ummahSacCommunitySurveyUrl),
      ('Ubuntu Sac State', AppStrings.ubuntuSacStateSurveyUrl),
      ('Ubuntu Sac Community', AppStrings.ubuntuSacCommunitySurveyUrl),
      ('SOMOS Something Missing?', AppStrings.somosSomethingMissingSurveyUrl),
      ('UMMAH Something Missing?', AppStrings.ummahSomethingMissingSurveyUrl),
      ('UBUNTU Something Missing?', AppStrings.ubuntuSomethingMissingSurveyUrl),
    ];

    for (final (title, url) in surveys) {
      final button = find.widgetWithText(ElevatedButton, title);
      expect(button, findsOneWidget);
      await tester.ensureVisible(button);
      await tester.tap(button);
      await tester.pumpAndSettle();
      expect(launcher.launchedUrls.last, url);
    }
    expect(launcher.launchedUrls, surveys.map((survey) => survey.$2).toList());
  });

  testWidgets('shows the Feedback and What is Missing survey buttons', (
    tester,
  ) async {
    await _pumpSurveys(tester);

    expect(
      find.widgetWithText(ElevatedButton, 'Feedback Survey'),
      findsOneWidget,
    );
    expect(
      find.widgetWithText(ElevatedButton, 'What is Missing Survey'),
      findsOneWidget,
    );
  });

  testWidgets('hides the add survey button from non-admins', (tester) async {
    AuthService.isAdmin = false;
    await _pumpSurveys(tester);

    expect(find.byTooltip('Add survey'), findsNothing);
  });

  testWidgets('admin can add a survey from the plus icon popup', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    AuthService.isAdmin = true;
    await _pumpSurveys(tester);

    tester.semantics.tap(semanticTapByTooltip('Add survey'));
    await tester.pumpAndSettle();

    expect(find.text('Add Survey'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Survey Name'),
      'Campus Climate Survey',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Survey Link'),
      'https://example.com/climate',
    );
    await tester.tap(find.widgetWithText(ElevatedButton, 'Add'));
    await tester.pumpAndSettle();

    expect(find.text('Add Survey'), findsNothing);
    // New surveys go to the end of the list, below the contact card.
    await tester.scrollUntilVisible(
      find.widgetWithText(ElevatedButton, 'Campus Climate Survey'),
      200,
      // .first is the list itself; the selectable email text has its own.
      scrollable: find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    expect(
      find.widgetWithText(ElevatedButton, 'Campus Climate Survey'),
      findsOneWidget,
    );
    semantics.dispose();
  });

  testWidgets('add survey popup rejects a missing name and bad link', (
    tester,
  ) async {
    AuthService.isAdmin = true;
    await _pumpSurveys(tester);

    await tester.tap(find.byTooltip('Add survey'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Survey Link'),
      'not a link',
    );
    await tester.tap(find.widgetWithText(ElevatedButton, 'Add'));
    await tester.pumpAndSettle();

    expect(find.text('Enter a survey name'), findsOneWidget);
    expect(
      find.text('Enter a full link starting with https://'),
      findsOneWidget,
    );
    expect(find.text('Add Survey'), findsOneWidget);
  });

  testWidgets('hides edit and delete from non-admins', (tester) async {
    AuthService.isAdmin = false;
    await _pumpSurveys(tester);

    expect(find.byTooltip('Edit Feedback Survey'), findsNothing);
    expect(find.byTooltip('Delete Feedback Survey'), findsNothing);
  });

  testWidgets('admin sees edit and delete actions on every survey', (
    tester,
  ) async {
    AuthService.isAdmin = true;
    await _pumpSurveys(tester);

    for (final title in ['Feedback Survey', 'What is Missing Survey']) {
      expect(find.byTooltip('Edit $title'), findsOneWidget);
      expect(find.byTooltip('Delete $title'), findsOneWidget);
    }
    // Same icons the Announcements and Scholarships cards use.
    expect(find.byIcon(Icons.edit_outlined), findsNWidgets(2));
    expect(find.byIcon(Icons.delete_outline), findsNWidgets(2));
  });

  testWidgets('edit action opens the editor for the selected survey', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    AuthService.isAdmin = true;
    await _pumpSurveys(tester);

    tester.semantics.tap(semanticTapByTooltip('Edit What is Missing Survey'));
    await tester.pumpAndSettle();

    expect(find.text('Edit Survey'), findsOneWidget);
    final fields = tester
        .widgetList<TextFormField>(find.byType(TextFormField))
        .toList();
    expect(fields[0].controller?.text, 'What is Missing Survey');
    expect(fields[2].controller?.text, 'https://example.com/missing');
    semantics.dispose();
  });

  testWidgets('delete removes only the chosen survey', (tester) async {
    final semantics = tester.ensureSemantics();
    AuthService.isAdmin = true;
    await _pumpSurveys(tester);

    tester.semantics.tap(semanticTapByTooltip('Delete What is Missing Survey'));
    await tester.pumpAndSettle();
    expect(find.text('Delete Survey'), findsOneWidget);
    await tester.tap(find.widgetWithText(ElevatedButton, 'Delete'));
    await tester.pumpAndSettle();

    expect(
      find.widgetWithText(ElevatedButton, 'What is Missing Survey'),
      findsNothing,
    );
    expect(
      find.widgetWithText(ElevatedButton, 'Feedback Survey'),
      findsOneWidget,
    );
    semantics.dispose();
  });

  testWidgets('admin can edit a survey', (tester) async {
    final semantics = tester.ensureSemantics();
    AuthService.isAdmin = true;
    await _pumpSurveys(tester);

    tester.semantics.tap(semanticTapByTooltip('Edit Feedback Survey'));
    await tester.pumpAndSettle();

    expect(find.text('Edit Survey'), findsOneWidget);

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Survey Name'),
      'App Feedback',
    );
    await tester.tap(find.widgetWithText(ElevatedButton, 'Update'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(ElevatedButton, 'App Feedback'), findsOneWidget);
    expect(
      find.widgetWithText(ElevatedButton, 'Feedback Survey'),
      findsNothing,
    );
    semantics.dispose();
  });

  testWidgets('admin can delete a survey after confirming', (tester) async {
    final semantics = tester.ensureSemantics();
    AuthService.isAdmin = true;
    await _pumpSurveys(tester);

    tester.semantics.tap(semanticTapByTooltip('Delete Feedback Survey'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Delete'));
    await tester.pumpAndSettle();

    expect(
      find.widgetWithText(ElevatedButton, 'Feedback Survey'),
      findsNothing,
    );
    expect(
      find.widgetWithText(ElevatedButton, 'What is Missing Survey'),
      findsOneWidget,
    );
    semantics.dispose();
  });

  testWidgets('shows an error when surveys cannot be loaded', (tester) async {
    await _pumpSurveys(tester, client: _surveysClient(getStatus: 500));

    expect(
      find.text('Could not load surveys. Please try again.'),
      findsOneWidget,
    );
  });

  // P1-222: admin requests carry the login token.
  testWidgets('delete sends the admin login token', (tester) async {
    final semantics = tester.ensureSemantics();
    AuthService.isAdmin = true;
    AuthService.token = 'test-token';
    String? deleteAuth;
    final client = _surveysClient(
      onRequest: (request) {
        if (request.method == 'DELETE') {
          deleteAuth = request.headers['Authorization'];
        }
      },
    );
    await _pumpSurveys(tester, client: client);

    tester.semantics.tap(semanticTapByTooltip('Delete Feedback Survey'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Delete'));
    await tester.pumpAndSettle();

    expect(deleteAuth, 'Bearer test-token');
    semantics.dispose();
  });

  testWidgets('a rejected login logs out and keeps the survey', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    AuthService.isAdmin = true;
    AuthService.token = 'expired-token';
    await _pumpSurveys(tester, client: _surveysClient(deleteStatus: 401));

    tester.semantics.tap(semanticTapByTooltip('Delete Feedback Survey'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ElevatedButton, 'Delete'));
    await tester.pumpAndSettle();

    expect(find.text(AuthService.loginExpiredMessage), findsOneWidget);
    expect(AuthService.isAdmin, isFalse);
    expect(AuthService.token, isNull);
    expect(
      find.widgetWithText(ElevatedButton, 'Feedback Survey'),
      findsOneWidget,
    );
    semantics.dispose();
  });

  // Store review: a sleeping server shouldn't leave a blank page.
  testWidgets('keeps the built in surveys and offers a retry when loading fails', (
    tester,
  ) async {
    await _pumpSurveys(tester, client: _surveysClient(getStatus: 500));

    expect(find.widgetWithText(SnackBarAction, 'Retry'), findsOneWidget);
    expect(find.byType(ElevatedButton), findsWidgets);
  });

  testWidgets('shows a way to email the team', (tester) async {
    await _pumpSurveys(tester);

    expect(find.byKey(const Key('contactUsCard')), findsOneWidget);
    expect(find.text(AppStrings.contactEmail), findsOneWidget);
    expect(find.byKey(const Key('contactUsEmailButton')), findsOneWidget);
  });
}
