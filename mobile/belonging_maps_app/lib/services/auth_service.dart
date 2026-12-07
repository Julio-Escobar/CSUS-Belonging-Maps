import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// What happened when we tried to log in.
enum LoginResult {
  /// Backend accepted the credentials.
  success,

  /// Backend answered but rejected the credentials.
  invalidCredentials,

  /// Backend never answered (timeout, no network, server down).
  serverUnreachable,

  /// API_BASE_URL is missing from .env so we don't know where to call.
  missingBaseUrl,
}

/// What happened when an admin tried to change their password (P1-331).
enum ChangePasswordResult {
  success,

  /// Current password (or the saved username) was rejected.
  invalidCurrentPassword,

  /// Logged-in account is not an administrator.
  forbidden,

  /// Backend rejected the new password (too short, same as current).
  invalidNewPassword,

  serverUnreachable,
  missingBaseUrl,

  /// No username was saved at login, so we can't say whose password to change.
  notLoggedIn,
}

/// What happened when an admin asked for a recovery code by email.
enum ForgotPasswordResult {
  /// Request accepted. The server gives the same answer for unknown
  /// usernames, so this does not prove the account exists.
  sent,

  /// The server has no recovery email set up (503) or sending failed (502).
  unavailable,

  serverUnreachable,
  missingBaseUrl,
}

/// What happened when an admin tried to reset their password with the code.
enum ResetPasswordResult {
  success,

  /// Code is wrong, expired, already used, or the password was rejected.
  rejected,

  serverUnreachable,
  missingBaseUrl,
}

/// Holds the admin flag for the whole app and talks to the backend login
/// endpoint. The flag is saved with SharedPreferences so an admin stays logged
/// in across app restarts (P1-216) until they log out (P1-217).
class AuthService {
  static bool isAdmin = false;

  /// Overrides compile-time configuration in widget and service tests.
  static String? baseUrlOverride;

  /// Username of the logged-in admin, kept so they can change their password
  /// later (P1-331). Null when nobody is logged in.
  static String? username;

  /// SharedPreferences key for the persisted admin flag.
  static const String isAdminKey = 'auth_is_admin';

  /// SharedPreferences key for the logged-in username.
  static const String usernameKey = 'auth_username';

  /// Login token from the backend (P1-222). Sent as a Bearer token on every
  /// add, edit, delete and image upload. Null when nobody is logged in.
  static String? token;

  /// SharedPreferences key for the login token.
  static const String tokenKey = 'auth_token';

  /// Shown when the backend rejects the saved token (it expired or the
  /// server's key changed). The app logs out so the admin can log in again.
  static const String loginExpiredMessage =
      'Your admin login expired. Log in again to make changes.';

  /// Headers for admin requests. Pass [json] for requests with a JSON body.
  static Map<String, String> authHeaders({bool json = false}) {
    final saved = token;
    return {
      if (json) 'Content-Type': 'application/json',
      if (saved != null) 'Authorization': 'Bearer $saved',
    };
  }

  /// True when an admin request came back 401 or 403, meaning the login is
  /// no longer valid. Logs out so the admin controls hide (P1-222).
  static Future<bool> handleRejectedLogin(int statusCode) async {
    if (statusCode != 401 && statusCode != 403) return false;
    await logout();
    return true;
  }

  /// Shortest new password the backend accepts (matches AuthController).
  static const int minPasswordLength = 8;

  /// How long we wait for the backend before giving up (P1-215).
  static const Duration loginTimeout = Duration(seconds: 10);

  /// The hosted backend. Release builds use it unless they're given another
  /// https URL, so a store build can't ship pointing at a dev machine.
  static const String productionBaseUrl =
      'https://belongingmaps-api.azurewebsites.net';

  /// Base URL of the backend (P1-214). In order:
  /// 1. `--dart-define=API_BASE_URL=...` at build time
  /// 2. API_BASE_URL in .env
  /// Release builds ignore anything that isn't https (like the emulator's
  /// http://10.0.2.2 from .env.example) and use [productionBaseUrl].
  /// Debug builds return null when nothing is set.
  static String? get baseUrl => resolveBaseUrl(
    defined: baseUrlOverride ?? const String.fromEnvironment('API_BASE_URL'),
    fromEnv: dotenv.isInitialized ? dotenv.env['API_BASE_URL'] : null,
    isRelease: kReleaseMode,
  );

  @visibleForTesting
  static String? resolveBaseUrl({
    required String? defined,
    required String? fromEnv,
    required bool isRelease,
  }) {
    String? value = defined?.trim();
    if (value == null || value.isEmpty) value = fromEnv?.trim();
    if (value != null && value.isEmpty) value = null;
    if (isRelease && (value == null || !value.startsWith('https://'))) {
      value = productionBaseUrl;
    }
    if (value == null) return null;
    // Strip a trailing slash so we can safely append paths.
    return value.endsWith('/') ? value.substring(0, value.length - 1) : value;
  }

  /// POSTs the credentials to /api/auth/login. Pass a [client] in tests to
  /// fake the network.
  static Future<LoginResult> login(
    String username,
    String password, {
    http.Client? client,
  }) async {
    final base = baseUrl;
    if (base == null) return LoginResult.missingBaseUrl;

    final url = Uri.parse('$base/api/auth/login');
    final httpClient = client ?? http.Client();

    try {
      final response = await httpClient
          .post(
            url,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'username': username, 'password': password}),
          )
          .timeout(loginTimeout);

      if (response.statusCode != 200) {
        isAdmin = false;
        return LoginResult.invalidCredentials;
      }

      final data = jsonDecode(response.body);
      final savedToken = data is Map ? data['token'] : null;
      isAdmin =
          data is Map &&
          data['role'] == 'Admin' &&
          savedToken is String &&
          savedToken.isNotEmpty;
      AuthService.username = isAdmin ? username : null;
      token = isAdmin ? savedToken as String : null;
      await saveLogin();
      return LoginResult.success;
    } on TimeoutException {
      return LoginResult.serverUnreachable;
    } on SocketException {
      return LoginResult.serverUnreachable;
    } on http.ClientException {
      return LoginResult.serverUnreachable;
    } finally {
      // Only close clients we created; the caller owns an injected one.
      if (client == null) httpClient.close();
    }
  }

  /// Persists the current admin flag and login token (P1-216, P1-222).
  static Future<void> saveLogin() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(isAdminKey, isAdmin);
    final name = username;
    if (name == null) {
      await prefs.remove(usernameKey);
    } else {
      await prefs.setString(usernameKey, name);
    }
    final savedToken = token;
    if (savedToken == null) {
      await prefs.remove(tokenKey);
    } else {
      await prefs.setString(tokenKey, savedToken);
    }
  }

  /// Restores the admin flag saved by [saveLogin]. Call before runApp so the
  /// first screen already knows whether to show admin controls (P1-216).
  static Future<void> loadLogin() async {
    final prefs = await SharedPreferences.getInstance();
    // A login saved before tokens existed has no token, so it counts as
    // logged out and the admin just logs in again (P1-222).
    token = prefs.getString(tokenKey);
    isAdmin = (prefs.getBool(isAdminKey) ?? false) && token != null;
    username = isAdmin ? prefs.getString(usernameKey) : null;
    if (!isAdmin) token = null;
  }

  /// Clears the saved login and drops back to user mode (P1-217).
  static Future<void> logout() async {
    isAdmin = false;
    username = null;
    token = null;
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(isAdminKey);
    await prefs.remove(usernameKey);
    await prefs.remove(tokenKey);
  }

  /// POSTs to /api/auth/change-password for the logged-in admin (P1-331).
  /// The backend checks [currentPassword] with BCrypt before saving the new
  /// hash. Pass a [client] in tests to fake the network.
  static Future<ChangePasswordResult> changePassword(
    String currentPassword,
    String newPassword, {
    http.Client? client,
  }) async {
    final name = username;
    if (!isAdmin || name == null) return ChangePasswordResult.notLoggedIn;

    final base = baseUrl;
    if (base == null) return ChangePasswordResult.missingBaseUrl;

    final url = Uri.parse('$base/api/auth/change-password');
    final httpClient = client ?? http.Client();

    try {
      final response = await httpClient
          .post(
            url,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'username': name,
              'currentPassword': currentPassword,
              'newPassword': newPassword,
            }),
          )
          .timeout(loginTimeout);

      switch (response.statusCode) {
        case 200:
          return ChangePasswordResult.success;
        case 401:
          return ChangePasswordResult.invalidCurrentPassword;
        case 403:
          return ChangePasswordResult.forbidden;
        case 400:
          return ChangePasswordResult.invalidNewPassword;
        default:
          return ChangePasswordResult.serverUnreachable;
      }
    } on TimeoutException {
      return ChangePasswordResult.serverUnreachable;
    } on SocketException {
      return ChangePasswordResult.serverUnreachable;
    } on http.ClientException {
      return ChangePasswordResult.serverUnreachable;
    } finally {
      if (client == null) httpClient.close();
    }
  }

  /// POSTs to /api/auth/forgot-password. The backend emails a 6 digit code to
  /// the admin recovery address on the server, not to anything typed here.
  static Future<ForgotPasswordResult> requestRecoveryCode(
    String username, {
    http.Client? client,
  }) async {
    final base = baseUrl;
    if (base == null) return ForgotPasswordResult.missingBaseUrl;

    final url = Uri.parse('$base/api/auth/forgot-password');
    final httpClient = client ?? http.Client();

    try {
      final response = await httpClient
          .post(
            url,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'username': username}),
          )
          .timeout(loginTimeout);

      if (response.statusCode == 200) return ForgotPasswordResult.sent;
      if (response.statusCode == 502 || response.statusCode == 503) {
        return ForgotPasswordResult.unavailable;
      }
      return ForgotPasswordResult.serverUnreachable;
    } on TimeoutException {
      return ForgotPasswordResult.serverUnreachable;
    } on SocketException {
      return ForgotPasswordResult.serverUnreachable;
    } on http.ClientException {
      return ForgotPasswordResult.serverUnreachable;
    } finally {
      if (client == null) httpClient.close();
    }
  }

  /// POSTs to /api/auth/reset-password with the emailed [code].
  static Future<ResetPasswordResult> resetPassword(
    String username,
    String code,
    String newPassword, {
    http.Client? client,
  }) async {
    final base = baseUrl;
    if (base == null) return ResetPasswordResult.missingBaseUrl;

    final url = Uri.parse('$base/api/auth/reset-password');
    final httpClient = client ?? http.Client();

    try {
      final response = await httpClient
          .post(
            url,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'username': username,
              'code': code,
              'newPassword': newPassword,
            }),
          )
          .timeout(loginTimeout);

      if (response.statusCode == 200) return ResetPasswordResult.success;
      if (response.statusCode == 400) return ResetPasswordResult.rejected;
      return ResetPasswordResult.serverUnreachable;
    } on TimeoutException {
      return ResetPasswordResult.serverUnreachable;
    } on SocketException {
      return ResetPasswordResult.serverUnreachable;
    } on http.ClientException {
      return ResetPasswordResult.serverUnreachable;
    } finally {
      if (client == null) httpClient.close();
    }
  }
}
