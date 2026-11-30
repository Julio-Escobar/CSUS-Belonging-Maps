import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../services/auth_service.dart';

/// Admin account recovery. Step 1 asks the backend to email a 6 digit code to
/// the admin recovery email. Step 2 takes that code and a new password.
/// Opened from "Forgot password?" on the login screen.
class ForgotPasswordScreen extends StatefulWidget {
  /// Optional HTTP client so tests can fake the backend.
  final http.Client? client;

  /// Username already typed on the login screen, if any.
  final String initialUsername;

  const ForgotPasswordScreen({
    super.key,
    this.client,
    this.initialUsername = '',
  });

  @override
  State<ForgotPasswordScreen> createState() => _ForgotPasswordScreenState();
}

class _ForgotPasswordScreenState extends State<ForgotPasswordScreen> {
  final _requestFormKey = GlobalKey<FormState>();
  final _resetFormKey = GlobalKey<FormState>();
  late final TextEditingController _usernameController;
  final _codeController = TextEditingController();
  final _newController = TextEditingController();
  final _confirmController = TextEditingController();

  bool _codeSent = false;
  bool _isBusy = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _usernameController = TextEditingController(text: widget.initialUsername);
  }

  @override
  void dispose() {
    _usernameController.dispose();
    _codeController.dispose();
    _newController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  String? _validateUsername(String? value) {
    if (value == null || value.trim().isEmpty) {
      return 'Enter the admin username';
    }
    return null;
  }

  String? _validateCode(String? value) {
    final code = value?.trim() ?? '';
    if (!RegExp(r'^\d{6}$').hasMatch(code)) return 'Enter the 6 digit code';
    return null;
  }

  String? _validateNew(String? value) {
    if (value == null || value.isEmpty) return 'Enter a new password';
    if (value.length < AuthService.minPasswordLength) {
      return 'Use at least ${AuthService.minPasswordLength} characters';
    }
    return null;
  }

  String? _validateConfirm(String? value) {
    if (value == null || value.isEmpty) return 'Confirm your new password';
    if (value != _newController.text) return 'Passwords do not match';
    return null;
  }

  Future<void> _requestCode() async {
    if (_isBusy) return;
    setState(() => _errorMessage = null);
    if (!(_requestFormKey.currentState?.validate() ?? false)) return;

    setState(() => _isBusy = true);
    final result = await AuthService.requestRecoveryCode(
      _usernameController.text.trim(),
      client: widget.client,
    );
    if (!mounted) return;
    setState(() => _isBusy = false);

    switch (result) {
      case ForgotPasswordResult.sent:
        setState(() => _codeSent = true);
        break;
      case ForgotPasswordResult.unavailable:
        setState(
          () => _errorMessage =
              "Account recovery isn't available right now. Try again later.",
        );
        break;
      case ForgotPasswordResult.serverUnreachable:
        setState(
          () => _errorMessage =
              "Can't reach the server. Check your connection and try again.",
        );
        break;
      case ForgotPasswordResult.missingBaseUrl:
        setState(
          () => _errorMessage =
              'API_BASE_URL is missing from .env. See .env.example.',
        );
        break;
    }
  }

  Future<void> _resetPassword() async {
    if (_isBusy) return;
    setState(() => _errorMessage = null);
    if (!(_resetFormKey.currentState?.validate() ?? false)) return;

    setState(() => _isBusy = true);
    final result = await AuthService.resetPassword(
      _usernameController.text.trim(),
      _codeController.text.trim(),
      _newController.text,
      client: widget.client,
    );
    if (!mounted) return;
    setState(() => _isBusy = false);

    switch (result) {
      case ResetPasswordResult.success:
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Password reset. Log in with your new password.'),
          ),
        );
        Navigator.of(context).pop();
        break;
      case ResetPasswordResult.rejected:
        setState(
          () => _errorMessage =
              'That code is invalid or has expired. Request a new one.',
        );
        break;
      case ResetPasswordResult.serverUnreachable:
        setState(
          () => _errorMessage =
              "Can't reach the server. Check your connection and try again.",
        );
        break;
      case ResetPasswordResult.missingBaseUrl:
        setState(
          () => _errorMessage =
              'API_BASE_URL is missing from .env. See .env.example.',
        );
        break;
    }
  }

  Widget _busyOr(String label, String semanticsLabel) {
    if (!_isBusy) return Text(label);
    return SizedBox(
      width: 20,
      height: 20,
      child: CircularProgressIndicator(
        strokeWidth: 2,
        semanticsLabel: semanticsLabel,
      ),
    );
  }

  Widget _error(ColorScheme colors) {
    if (_errorMessage == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Semantics(
        liveRegion: true,
        child: Text(_errorMessage!, style: TextStyle(color: colors.error)),
      ),
    );
  }

  Widget _requestStep(ColorScheme colors) {
    return Form(
      key: _requestFormKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Enter the admin username. We will email a recovery code to the '
            'admin recovery email for this app.',
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _usernameController,
            decoration: const InputDecoration(labelText: 'Username'),
            autofillHints: const [AutofillHints.username],
            textInputAction: TextInputAction.done,
            validator: _validateUsername,
            onFieldSubmitted: (_) => _requestCode(),
          ),
          _error(colors),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: _isBusy ? null : _requestCode,
            child: _busyOr('Send recovery code', 'Sending recovery code'),
          ),
        ],
      ),
    );
  }

  Widget _resetStep(ColorScheme colors) {
    return Form(
      key: _resetFormKey,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'If that admin account exists, a 6 digit code was sent to the '
            'admin recovery email. It expires in 15 minutes.',
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _codeController,
            decoration: const InputDecoration(labelText: 'Recovery code'),
            keyboardType: TextInputType.number,
            autofillHints: const [AutofillHints.oneTimeCode],
            textInputAction: TextInputAction.next,
            maxLength: 6,
            validator: _validateCode,
          ),
          TextFormField(
            controller: _newController,
            decoration: InputDecoration(
              labelText: 'New password',
              helperText:
                  'At least ${AuthService.minPasswordLength} characters',
            ),
            obscureText: true,
            autofillHints: const [AutofillHints.newPassword],
            textInputAction: TextInputAction.next,
            validator: _validateNew,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _confirmController,
            decoration: const InputDecoration(
              labelText: 'Confirm new password',
            ),
            obscureText: true,
            autofillHints: const [AutofillHints.newPassword],
            textInputAction: TextInputAction.done,
            validator: _validateConfirm,
            onFieldSubmitted: (_) => _resetPassword(),
          ),
          _error(colors),
          const SizedBox(height: 24),
          ElevatedButton(
            onPressed: _isBusy ? null : _resetPassword,
            child: _busyOr('Reset password', 'Resetting password'),
          ),
          TextButton(
            onPressed: _isBusy
                ? null
                : () => setState(() {
                    _codeSent = false;
                    _errorMessage = null;
                  }),
            child: const Text('Send a new code'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Reset Password')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: _codeSent ? _resetStep(colors) : _requestStep(colors),
        ),
      ),
    );
  }
}
