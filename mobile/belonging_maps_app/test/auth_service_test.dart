import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:belonging_maps_app/services/auth_service.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AuthService.isAdmin = false;
    AuthService.token = null;
    dotenv.loadFromString(envString: 'API_BASE_URL=http://localhost:5162');
  });

  tearDown(() {
    AuthService.isAdmin = false;
    AuthService.token = null;
  });

  group('saveLogin / loadLogin / logout (P1-216, P1-217)', () {
    test('saveLogin persists the admin flag and loadLogin restores it',
        () async {
      AuthService.isAdmin = true;
      AuthService.token = 'test-token';
      await AuthService.saveLogin();

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool(AuthService.isAdminKey), isTrue);
      expect(prefs.getString(AuthService.tokenKey), 'test-token');

      // Simulate an app restart: the in-memory flag is gone, prefs are not.
      AuthService.isAdmin = false;
      AuthService.token = null;
      await AuthService.loadLogin();
      expect(AuthService.isAdmin, isTrue);
      expect(AuthService.token, 'test-token');
    });

    // P1-222: logins saved before tokens existed can't make admin requests.
    test('a saved login without a token loads as logged out', () async {
      SharedPreferences.setMockInitialValues({
        AuthService.isAdminKey: true,
        AuthService.usernameKey: 'admin',
      });
      await AuthService.loadLogin();
      expect(AuthService.isAdmin, isFalse);
      expect(AuthService.username, isNull);
      expect(AuthService.token, isNull);
    });

    test('loadLogin defaults to user mode when nothing is saved', () async {
      AuthService.isAdmin = true;
      await AuthService.loadLogin();
      expect(AuthService.isAdmin, isFalse);
    });

    test('logout clears the saved flag and drops to user mode', () async {
      AuthService.isAdmin = true;
      await AuthService.saveLogin();

      await AuthService.logout();
      expect(AuthService.isAdmin, isFalse);

      final prefs = await SharedPreferences.getInstance();
      expect(prefs.containsKey(AuthService.isAdminKey), isFalse);

      // A restart after logout must still be user mode.
      await AuthService.loadLogin();
      expect(AuthService.isAdmin, isFalse);
    });
  });

  group('login (P1-214, P1-215)', () {
    test('returns missingBaseUrl when API_BASE_URL is not set', () async {
      AuthService.baseUrlOverride = null;
      dotenv.env['API_BASE_URL'] = '';
      final result = await AuthService.login('admin', 'pw');
      expect(result, LoginResult.missingBaseUrl);
    });

    test('posts to <API_BASE_URL>/api/auth/login and saves an admin login',
        () async {
      AuthService.baseUrlOverride = 'http://example.test:5162/';
      Uri? calledUrl;
      final client = MockClient((request) async {
        calledUrl = request.url;
        expect(jsonDecode(request.body), {
          'username': 'admin',
          'password': 'pw',
        });
        return http.Response(
          jsonEncode({'role': 'Admin', 'token': 'test-token'}),
          200,
        );
      });

      final result = await AuthService.login('admin', 'pw', client: client);

      expect(result, LoginResult.success);
      expect(calledUrl.toString(), 'http://example.test:5162/api/auth/login');
      expect(AuthService.isAdmin, isTrue);
      expect(AuthService.token, 'test-token');
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool(AuthService.isAdminKey), isTrue);
      expect(prefs.getString(AuthService.tokenKey), 'test-token');
    });

    test('an admin response without a token does not log in as admin',
        () async {
      final client = MockClient(
        (_) async => http.Response(jsonEncode({'role': 'Admin'}), 200),
      );
      await AuthService.login('admin', 'pw', client: client);
      expect(AuthService.isAdmin, isFalse);
      expect(AuthService.token, isNull);
    });

    test('a non-admin role logs in without admin controls', () async {
      final client = MockClient(
        (_) async => http.Response(jsonEncode({'role': 'User'}), 200),
      );
      final result = await AuthService.login('bob', 'pw', client: client);
      expect(result, LoginResult.success);
      expect(AuthService.isAdmin, isFalse);
    });

    test('a 401 means invalid credentials', () async {
      AuthService.isAdmin = true;
      final client = MockClient((_) async => http.Response('', 401));
      final result = await AuthService.login('admin', 'wrong', client: client);
      expect(result, LoginResult.invalidCredentials);
      expect(AuthService.isAdmin, isFalse);
    });

    test('a SocketException means the server is unreachable', () async {
      final client = MockClient(
        (_) async => throw const SocketException('Connection refused'),
      );
      final result = await AuthService.login('admin', 'pw', client: client);
      expect(result, LoginResult.serverUnreachable);
    });

    test('a TimeoutException means the server is unreachable', () async {
      final client = MockClient(
        (_) async => throw TimeoutException('too slow'),
      );
      final result = await AuthService.login('admin', 'pw', client: client);
      expect(result, LoginResult.serverUnreachable);
    });
  });

  group('admin request headers (P1-222)', () {
    test('authHeaders adds the Bearer token when logged in', () {
      AuthService.token = 'test-token';
      expect(AuthService.authHeaders(json: true), {
        'Content-Type': 'application/json',
        'Authorization': 'Bearer test-token',
      });
    });

    test('authHeaders has no Authorization header when logged out', () {
      expect(AuthService.authHeaders(), isEmpty);
    });

    test('a 401 logs the admin out', () async {
      AuthService.isAdmin = true;
      AuthService.token = 'old-token';
      await AuthService.saveLogin();

      expect(await AuthService.handleRejectedLogin(401), isTrue);
      expect(AuthService.isAdmin, isFalse);
      expect(AuthService.token, isNull);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.containsKey(AuthService.tokenKey), isFalse);
    });

    test('other status codes leave the login alone', () async {
      AuthService.isAdmin = true;
      AuthService.token = 'test-token';
      expect(await AuthService.handleRejectedLogin(200), isFalse);
      expect(await AuthService.handleRejectedLogin(500), isFalse);
      expect(AuthService.isAdmin, isTrue);
    });
  });

  // Store builds must never point at a dev machine.
  group('resolveBaseUrl', () {
    test('release builds ignore http and use the hosted API', () {
      expect(
        AuthService.resolveBaseUrl(
          defined: '',
          fromEnv: 'http://10.0.2.2:5162',
          isRelease: true,
        ),
        AuthService.productionBaseUrl,
      );
    });

    test('release builds use the hosted API when nothing is set', () {
      expect(
        AuthService.resolveBaseUrl(defined: '', fromEnv: null, isRelease: true),
        AuthService.productionBaseUrl,
      );
    });

    test('a dart-define beats .env and drops the trailing slash', () {
      expect(
        AuthService.resolveBaseUrl(
          defined: 'https://staging.example.test/',
          fromEnv: 'http://10.0.2.2:5162',
          isRelease: true,
        ),
        'https://staging.example.test',
      );
    });

    test('debug builds keep the .env value, even http', () {
      expect(
        AuthService.resolveBaseUrl(
          defined: '',
          fromEnv: 'http://10.0.2.2:5162',
          isRelease: false,
        ),
        'http://10.0.2.2:5162',
      );
    });

    test('debug builds with nothing set return null', () {
      expect(
        AuthService.resolveBaseUrl(defined: '', fromEnv: '', isRelease: false),
        isNull,
      );
    });
  });
}
