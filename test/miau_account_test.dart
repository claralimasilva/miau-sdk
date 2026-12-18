import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:miau_sdk/miau_sdk.dart';

final _callback = Uri.parse('fixture://auth/return?state=verified');
final _example = Uri.https('account.example.invalid', '/authorise');

class _ExistingBackend {
  MiauAccountIdentity? session;
  bool confirmationRequired = true;
  bool hasLocalData = true;
  bool browserPending = false;
  Uri browserUrl = _example;
  bool recoveryEstablishesSession = false;
  bool signInEstablishesSession = true;
  Completer<void>? blockedSignIn;
  final calls = <String>[];

  MiauAccountHooks get hooks => MiauAccountHooks(
    readSession: () async => session,
    signIn: (email, password) async {
      calls.add('signIn:$email');
      await blockedSignIn?.future;
      if (confirmationRequired) {
        throw const MiauAccountFailure(MiauAccountError.emailNotConfirmed);
      }
      if (signInEstablishesSession) {
        session = MiauAccountIdentity(id: 'existing-a', email: email);
      }
    },
    signUp: (email, password) async {
      calls.add('signUp:$email');
      if (confirmationRequired) return false;
      session = MiauAccountIdentity(id: 'existing-a', email: email);
      return true;
    },
    confirmSignup: (email, code) async {
      calls.add('confirm:$email');
      session = MiauAccountIdentity(id: 'existing-a', email: email);
    },
    resendSignup: (email) async => calls.add('resend:$email'),
    requestRecovery: (email) async => calls.add('recover:$email'),
    resetPassword: (email, code, password) async {
      calls.add('reset:$email');
      if (recoveryEstablishesSession) {
        session = MiauAccountIdentity(id: 'unexpected', email: email);
      }
    },
    signOut: () async {
      calls.add('signOut');
      session = null;
      browserPending = false;
    },
    browser: MiauAccountBrowserHooks(
      begin: () async {
        browserPending = true;
        return browserUrl;
      },
      complete: (callback) async {
        if (!browserPending || callback != _callback) {
          throw StateError('Auth callback not verified by backend');
        }
        browserPending = false;
        session = MiauAccountIdentity(
          id: 'separate-provider-subject',
          email: 'cat@example.invalid',
        );
      },
      cancel: () async => browserPending = false,
    ),
  );
}

Matcher _error(MiauAccountError code) => throwsA(
  isA<MiauAccountFailure>().having((error) => error.code, 'code', code),
);

void main() {
  test(
    'guest, signup, resend and confirmed session reuse original backend',
    () async {
      final backend = _ExistingBackend();
      final account = MiauAccountController(backend.hooks);
      expect((await account.continueAsGuest()).phase, MiauAccountPhase.guest);
      expect(backend.hasLocalData, isTrue);
      expect(backend.session, isNull);

      final signup = await account.signUpWithPassword(
        ' cat@example.invalid ',
        'password',
      );
      expect(signup.phase, MiauAccountPhase.awaitingEmailConfirmation);
      expect(signup.pendingEmail, 'cat@example.invalid');
      await account.resendEmailConfirmation();
      await expectLater(
        account.confirmEmail('not a code'),
        _error(MiauAccountError.invalidCode),
      );
      final confirmed = await account.confirmEmail('123456');
      expect(confirmed.account?.id, 'existing-a');
      expect(confirmed.pendingEmail, isNull);

      final reopened = MiauAccountController(backend.hooks);
      expect(
        (await reopened.restoreSession()).account?.id,
        confirmed.account?.id,
      );
      await expectLater(
        reopened.continueAsGuest(),
        _error(MiauAccountError.alreadySignedIn),
      );
      expect((await reopened.signOut()).phase, MiauAccountPhase.guest);
      expect(backend.calls, [
        'signUp:cat@example.invalid',
        'resend:cat@example.invalid',
        'confirm:cat@example.invalid',
        'signOut',
      ]);
    },
  );

  test('password recovery uses isolated flow and never logs in', () async {
    final backend = _ExistingBackend();
    final account = MiauAccountController(backend.hooks);
    final unverified = await account.signInWithPassword(
      'cat@example.invalid',
      'old',
    );
    expect(unverified.phase, MiauAccountPhase.awaitingEmailConfirmation);
    await account.requestPasswordRecovery('another@example.invalid');
    await expectLater(
      account.confirmEmail('123456'),
      _error(MiauAccountError.actionUnavailable),
    );
    final reset = await account.resetPassword('123456', 'new password');
    expect(reset.phase, MiauAccountPhase.guest);
    expect(backend.session, isNull);
    expect(backend.calls.last, 'reset:another@example.invalid');
    backend.recoveryEstablishesSession = true;
    await account.requestPasswordRecovery('another@example.invalid');
    await expectLater(
      account.resetPassword('123456', 'new password'),
      _error(MiauAccountError.unexpectedRecoverySession),
    );
    expect(account.state.phase, MiauAccountPhase.unknown);
  });

  test(
    'browser callback is delegated after a restart, never linked by email',
    () async {
      final backend = _ExistingBackend()..confirmationRequired = false;
      final account = MiauAccountController(backend.hooks);
      final email = await account.signInWithPassword(
        'cat@example.invalid',
        'old',
      );
      await account.signOut();
      expect(await account.beginBrowserSignIn(), _example);
      final reopened = MiauAccountController(backend.hooks);
      await expectLater(
        reopened.completeBrowserSignIn(
          Uri.parse('fixture://auth/return?state=wrong'),
        ),
        throwsStateError,
      );
      final browser = await reopened.completeBrowserSignIn(_callback);
      expect(browser.account?.email, email.account?.email);
      expect(browser.account?.id, isNot(email.account?.id));
      await reopened.signOut();
      await expectLater(
        reopened.completeBrowserSignIn(_callback),
        throwsStateError,
      );
    },
  );

  test(
    'rejects unsafe initial URL and applies only the new-password policy',
    () async {
      final backend = _ExistingBackend();
      final account = MiauAccountController(
        backend.hooks,
        minNewPasswordLength: 12,
      );
      for (final url in [
        'http://example.invalid/login',
        'https://user@example.invalid/login',
        '/login',
      ]) {
        backend.browserUrl = Uri.parse(url);
        await expectLater(
          account.beginBrowserSignIn(),
          _error(MiauAccountError.invalidBrowserUrl),
        );
        expect(backend.browserPending, isFalse);
      }
      expect(
        (await account.signInWithPassword('cat@example.invalid', 'old')).phase,
        MiauAccountPhase.awaitingEmailConfirmation,
      );
      await expectLater(
        account.signUpWithPassword('cat@example.invalid', 'short'),
        _error(MiauAccountError.invalidPassword),
      );
      expect(backend.calls, ['signIn:cat@example.invalid']);
    },
  );

  test('rejects concurrent login and disallows session-less success', () async {
    final gate = Completer<void>();
    final backend = _ExistingBackend()
      ..confirmationRequired = false
      ..signInEstablishesSession = false
      ..blockedSignIn = gate;
    final account = MiauAccountController(backend.hooks);
    final first = account.signInWithPassword('cat@example.invalid', 'old');
    expect(account.busy, isTrue);
    await expectLater(
      account.continueAsGuest(),
      _error(MiauAccountError.operationInProgress),
    );
    final missing = expectLater(
      first,
      _error(MiauAccountError.noVerifiedSession),
    );
    gate.complete();
    await missing;
    expect(account.busy, isFalse);
    expect(account.state.account, isNull);
  });
}
