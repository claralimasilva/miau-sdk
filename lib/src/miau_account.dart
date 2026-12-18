/// A UI-facing snapshot of an account authenticated by the host's provider.
/// [id] is the verified, stable provider subject, never a lookup by email.
class MiauAccountIdentity {
  MiauAccountIdentity({required this.id, this.email}) {
    if (id.trim().isEmpty) {
      throw ArgumentError('A conta autenticada precisa de um identificador.');
    }
  }

  final String id;
  final String? email;
}

enum MiauAccountPhase {
  unknown,
  guest,
  awaitingEmailConfirmation,
  awaitingRecoveryCode,
  awaitingBrowser,
  signedIn,
}

class MiauAccountState {
  const MiauAccountState._(this.phase, {this.account, this.pendingEmail});

  final MiauAccountPhase phase;
  final MiauAccountIdentity? account;

  /// Used only to complete the current email challenge; never persisted.
  final String? pendingEmail;
}

enum MiauAccountError {
  operationInProgress,
  invalidEmail,
  invalidBrowserUrl,
  invalidPassword,
  invalidCode,
  actionUnavailable,
  noVerifiedSession,
  alreadySignedIn,
  emailNotConfirmed,
  unexpectedRecoverySession,
}

class MiauAccountFailure implements Exception {
  const MiauAccountFailure(this.code);
  final MiauAccountError code;

  @override
  String toString() => 'MiauAccountFailure(${code.name})';
}

/// The app keeps its existing OAuth client, pending challenge, callback URI,
/// PKCE/state validation, token exchange and verified session storage.
class MiauAccountBrowserHooks {
  const MiauAccountBrowserHooks({
    required this.begin,
    required this.complete,
    required this.cancel,
  });

  final Future<Uri> Function() begin;
  final Future<void> Function(Uri callback) complete;
  final Future<void> Function() cancel;
}

/// Glue for an existing Conta Miau backend. The SDK never calls Supabase or
/// handles credentials directly beyond forwarding an in-flight request.
class MiauAccountHooks {
  const MiauAccountHooks({
    required this.readSession,
    required this.signIn,
    required this.signUp,
    required this.confirmSignup,
    required this.resendSignup,
    required this.requestRecovery,
    required this.resetPassword,
    required this.signOut,
    this.browser,
  });

  /// Return only an authenticated identity from the existing provider/session.
  /// A local guest has no identity. The email is display-only.
  final Future<MiauAccountIdentity?> Function() readSession;
  final Future<void> Function(String email, String password) signIn;

  /// True means the backend established a verified session. False means the
  /// app should show its existing email verification flow.
  final Future<bool> Function(String email, String password) signUp;
  final Future<void> Function(String email, String code) confirmSignup;
  final Future<void> Function(String email) resendSignup;
  final Future<void> Function(String email) requestRecovery;

  /// Use transient recovery credentials in an isolated client/session. Do
  /// not replace the app session or perform backups during password recovery.
  final Future<void> Function(String email, String code, String newPassword)
  resetPassword;

  /// Include the host's existing sign-out protections and local cleanup.
  final Future<void> Function() signOut;
  final MiauAccountBrowserHooks? browser;
}

/// One controller per account surface/client. Existing widgets can opt in
/// without changing routes, OAuth redirects, secure storage or startup.
class MiauAccountController {
  MiauAccountController(this.hooks, {this.minNewPasswordLength = 8}) {
    if (minNewPasswordLength < 1) {
      throw ArgumentError.value(minNewPasswordLength, 'minNewPasswordLength');
    }
  }

  final MiauAccountHooks hooks;

  /// A local form hint/guard. The backend always enforces its own policy.
  final int minNewPasswordLength;

  var _state = const MiauAccountState._(MiauAccountPhase.unknown);
  var _busy = false;

  MiauAccountState get state => _state;
  bool get busy => _busy;
  bool get supportsBrowserSignIn => hooks.browser != null;

  Future<T> _run<T>(Future<T> Function() action) async {
    if (_busy) {
      throw const MiauAccountFailure(MiauAccountError.operationInProgress);
    }
    _busy = true;
    try {
      return await action();
    } finally {
      _busy = false;
    }
  }

  MiauAccountState _update(
    MiauAccountPhase phase, {
    MiauAccountIdentity? account,
    String? pendingEmail,
  }) => _state = MiauAccountState._(
    phase,
    account: account,
    pendingEmail: pendingEmail,
  );

  Future<MiauAccountState> _loadSession() async {
    final account = await hooks.readSession();
    return account == null
        ? _update(MiauAccountPhase.guest)
        : _update(MiauAccountPhase.signedIn, account: account);
  }

  Future<void> _requireNoSession() async {
    final account = await hooks.readSession();
    if (account != null) {
      _update(MiauAccountPhase.signedIn, account: account);
      throw const MiauAccountFailure(MiauAccountError.alreadySignedIn);
    }
  }

  Future<MiauAccountState> _requireVerifiedSession() async {
    final account = await hooks.readSession();
    if (account == null) {
      throw const MiauAccountFailure(MiauAccountError.noVerifiedSession);
    }
    return _update(MiauAccountPhase.signedIn, account: account);
  }

  void _requirePhase(MiauAccountPhase phase) {
    if (_state.phase != phase) {
      throw const MiauAccountFailure(MiauAccountError.actionUnavailable);
    }
  }

  static String _email(String value) {
    final email = value.trim();
    if (!RegExp(r'^[^\s@]+@[^\s@]+$').hasMatch(email)) {
      throw const MiauAccountFailure(MiauAccountError.invalidEmail);
    }
    return email;
  }

  String _password(String value, {bool newPassword = false}) {
    if (value.isEmpty || (newPassword && value.length < minNewPasswordLength)) {
      throw const MiauAccountFailure(MiauAccountError.invalidPassword);
    }
    return value;
  }

  static String _code(String value) {
    final code = value.trim();
    if (!RegExp(r'^\d{6,10}$').hasMatch(code)) {
      throw const MiauAccountFailure(MiauAccountError.invalidCode);
    }
    return code;
  }

  MiauAccountBrowserHooks get _browser =>
      hooks.browser ??
      (throw const MiauAccountFailure(MiauAccountError.actionUnavailable));

  Future<MiauAccountState> restoreSession() => _run(_loadSession);

  /// Local-only usage does not start an anonymous Supabase identity or silently
  /// drop an existing signed-in session. Sign out explicitly if necessary.
  Future<MiauAccountState> continueAsGuest() => _run(() async {
    await _requireNoSession();
    // Cancel even from unknown state: the host may have an OAuth attempt
    // stored from a previous process. Guest mode must not leave it active.
    await hooks.browser?.cancel();
    return _update(MiauAccountPhase.guest);
  });

  Future<MiauAccountState> signInWithPassword(String email, String password) =>
      _run(() async {
        await _requireNoSession();
        final address = _email(email);
        final secret = _password(password);
        await hooks.browser?.cancel();
        try {
          await hooks.signIn(address, secret);
        } on MiauAccountFailure catch (failure) {
          if (failure.code != MiauAccountError.emailNotConfirmed) rethrow;
          return _update(
            MiauAccountPhase.awaitingEmailConfirmation,
            pendingEmail: address,
          );
        }
        return _requireVerifiedSession();
      });

  Future<MiauAccountState> signUpWithPassword(String email, String password) =>
      _run(() async {
        await _requireNoSession();
        final address = _email(email);
        final secret = _password(password, newPassword: true);
        await hooks.browser?.cancel();
        final signedIn = await hooks.signUp(address, secret);
        return signedIn
            ? _requireVerifiedSession()
            : _update(
                MiauAccountPhase.awaitingEmailConfirmation,
                pendingEmail: address,
              );
      });

  Future<MiauAccountState> confirmEmail(String code) => _run(() async {
    _requirePhase(MiauAccountPhase.awaitingEmailConfirmation);
    await _requireNoSession();
    await hooks.confirmSignup(_state.pendingEmail!, _code(code));
    return _requireVerifiedSession();
  });

  Future<void> resendEmailConfirmation() => _run(() async {
    _requirePhase(MiauAccountPhase.awaitingEmailConfirmation);
    await _requireNoSession();
    await hooks.resendSignup(_state.pendingEmail!);
  });

  Future<MiauAccountState> requestPasswordRecovery(String email) =>
      _run(() async {
        await _requireNoSession();
        final address = _email(email);
        await hooks.browser?.cancel();
        await hooks.requestRecovery(address);
        return _update(
          MiauAccountPhase.awaitingRecoveryCode,
          pendingEmail: address,
        );
      });

  Future<MiauAccountState> resetPassword(String code, String newPassword) =>
      _run(() async {
        _requirePhase(MiauAccountPhase.awaitingRecoveryCode);
        await _requireNoSession();
        await hooks.resetPassword(
          _state.pendingEmail!,
          _code(code),
          _password(newPassword, newPassword: true),
        );
        if (await hooks.readSession() != null) {
          _update(MiauAccountPhase.unknown);
          throw const MiauAccountFailure(
            MiauAccountError.unexpectedRecoverySession,
          );
        }
        return _update(MiauAccountPhase.guest);
      });

  /// Returns the URL picked by the existing browser flow (Google or central
  /// account page). Opening it remains the app's responsibility.
  Future<Uri> beginBrowserSignIn() => _run(() async {
    await _requireNoSession();
    final browser = _browser;
    final url = await browser.begin();
    if (url.scheme != 'https' || url.host.isEmpty || url.userInfo.isNotEmpty) {
      await browser.cancel();
      throw const MiauAccountFailure(MiauAccountError.invalidBrowserUrl);
    }
    _update(MiauAccountPhase.awaitingBrowser);
    return url;
  });

  /// Accepts a platform callback after restart as well as in-process. The
  /// adapter must reject unsolicited, expired, replayed and wrong-state
  /// callbacks; matching an email is never proof of identity.
  Future<MiauAccountState> completeBrowserSignIn(Uri callback) =>
      _run(() async {
        await _requireNoSession();
        if (_state.phase == MiauAccountPhase.awaitingEmailConfirmation ||
            _state.phase == MiauAccountPhase.awaitingRecoveryCode) {
          throw const MiauAccountFailure(MiauAccountError.actionUnavailable);
        }
        await _browser.complete(callback);
        return _requireVerifiedSession();
      });

  Future<MiauAccountState> cancelBrowserSignIn() => _run(() async {
    await _browser.cancel();
    return _loadSession();
  });

  Future<MiauAccountState> signOut() => _run(() async {
    await hooks.signOut();
    return _loadSession();
  });
}
