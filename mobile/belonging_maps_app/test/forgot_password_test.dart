import 'dart:convert';

import 'package:belonging_maps_app/screens/forgot_password_screen.dart';
import 'package:belonging_maps_app/services/auth_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'helpers/fake_api.dart';

// App side of admin account recovery. The backend half (code hashing,
// expiry, attempt limit, email) is covered by
// backend/BelongingMaps.API.Tests/AccountRecoveryTests.cs.

const _code = '123456';
const _next = 'recovered-password';

MockClient _backend(List<http.Request> requests, {int forgotStatus = 200}) {
  return MockClient((request) async {
    requests.add(request);
    final body = jsonDecode(request.body) as Map<String, dynamic>;
    switch (request.url.path) {
      case '/api/auth/forgot-password':
        return http.Response('{}', forgotStatus);
      case '/api/auth/reset-password':
        return body['code'] == _code
            ? http.Response('{}', 200)
            : http.Response('{}', 400);
    }
    return http.Response('', 404);
  });
}

Future<void> _open(WidgetTester tester, http.Client client) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => ForgotPasswordScreen(
                  client: client,
                  initialUsername: 'admin',
                ),
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('open'));
  await tester.pumpAndSettle();
}

void main() {
  setUp(loadTestEnv);

  group('AuthService recovery calls', () {
    test('requestRecoveryCode posts the username only', () async {
      final requests = <http.Request>[];

      final result = await AuthService.requestRecoveryCode(
        'admin',
        client: _backend(requests),
      );

      expect(result, ForgotPasswordResult.sent);
      expect(jsonDecode(requests.single.body), {'username': 'admin'});
    });

    test('requestRecoveryCode maps 503 to unavailable', () async {
      final result = await AuthService.requestRecoveryCode(
        'admin',
        client: _backend([], forgotStatus: 503),
      );

      expect(result, ForgotPasswordResult.unavailable);
    });

    test('resetPassword maps a bad code to rejected', () async {
      final result = await AuthService.resetPassword(
        'admin',
        '000000',
        _next,
        client: _backend([]),
      );

      expect(result, ResetPasswordResult.rejected);
    });
  });

  group('ForgotPasswordScreen', () {
    testWidgets('sends code, then resets with it and goes back', (
      tester,
    ) async {
      final requests = <http.Request>[];
      await _open(tester, _backend(requests));

      await tester.tap(find.text('Send recovery code'));
      await tester.pumpAndSettle();

      expect(find.text('Recovery code'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Recovery code'),
        _code,
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'New password'),
        _next,
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Confirm new password'),
        _next,
      );
      await tester.tap(find.text('Reset password'));
      await tester.pumpAndSettle();

      final reset = jsonDecode(requests.last.body);
      expect(reset, {'username': 'admin', 'code': _code, 'newPassword': _next});
      expect(find.byType(ForgotPasswordScreen), findsNothing);
      expect(find.textContaining('Password reset'), findsOneWidget);
    });

    testWidgets('shows an error for a wrong code and stays open', (
      tester,
    ) async {
      await _open(tester, _backend([]));
      await tester.tap(find.text('Send recovery code'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Recovery code'),
        '000000',
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'New password'),
        _next,
      );
      await tester.enterText(
        find.widgetWithText(TextFormField, 'Confirm new password'),
        _next,
      );
      await tester.tap(find.text('Reset password'));
      await tester.pumpAndSettle();

      expect(find.byType(ForgotPasswordScreen), findsOneWidget);
      expect(find.textContaining('invalid or has expired'), findsOneWidget);
    });

    testWidgets('does not call the server for a short code', (tester) async {
      final requests = <http.Request>[];
      await _open(tester, _backend(requests));
      await tester.tap(find.text('Send recovery code'));
      await tester.pumpAndSettle();
      requests.clear();

      await tester.enterText(
        find.widgetWithText(TextFormField, 'Recovery code'),
        '12',
      );
      await tester.tap(find.text('Reset password'));
      await tester.pumpAndSettle();

      expect(requests, isEmpty);
      expect(find.text('Enter the 6 digit code'), findsOneWidget);
    });
  });
}
