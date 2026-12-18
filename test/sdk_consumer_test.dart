import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:miau_sdk/miau_sdk.dart';

class _LocalLegalStore implements MiauLegalStorage {
  final records = <MiauLegalScope, MiauLegalRecord>{};
  int reads = 0;

  @override
  Future<MiauLegalRecord?> read(MiauLegalScope scope) async {
    reads++;
    return records[scope];
  }

  @override
  Future<void> write(MiauLegalScope scope, MiauLegalRecord record) async {
    records[scope] = record;
  }
}

void main() {
  testWidgets('host opts into account, documents and update independently', (
    tester,
  ) async {
    MiauAccountIdentity? identity;
    final account = MiauAccountController(
      MiauAccountHooks(
        readSession: () async => identity,
        signIn: (email, _) async {
          identity = MiauAccountIdentity(id: 'fake-subject-42', email: email);
        },
        signUp: (_, _) async => false,
        confirmSignup: (_, _) async {},
        resendSignup: (_) async {},
        requestRecovery: (_) async {},
        resetPassword: (_, _, _) async {},
        signOut: () async => identity = null,
      ),
    );
    final store = _LocalLegalStore();
    final docs = MiauLegalDocuments(
      termsVersion: '2026-12-18',
      termsUrl: Uri.https('example.com', '/termos'),
      privacyVersion: '2026-12-18',
      privacyUrl: Uri.https('example.com', '/privacidade'),
    );
    Uri? fetched;
    Uri? launched;
    final update = MiauUpdateClient(
      config: MiauUpdateConfig(
        packageName: 'com.example.demo',
        owner: 'miau-demo',
        repository: 'demo',
        apkAsset: 'demo.apk',
      ),
      isAndroidRelease: () => true,
      readPackage: () async => const MiauInstalledBuild(
        packageName: 'com.example.demo',
        version: '1.0.0',
        versionCode: 1,
      ),
      fetchManifest: (uri) async {
        fetched = uri;
        return const MiauUpdateResponse(
          200,
          '{"version":"1.1.0","versionCode":2,"apkUrl":'
          '"https://github.com/miau-demo/demo/releases/download/v1.1.0/demo.apk"}',
        );
      },
      launch: (uri) async {
        launched = uri;
        return true;
      },
    );
    MiauLegalScope? scope;
    MiauUpdateResult? result;

    await tester.pumpWidget(
      MaterialApp(
        theme: miauTheme(Brightness.light),
        darkTheme: miauTheme(Brightness.dark),
        home: Material(
          child: StatefulBuilder(
            builder: (context, setState) => MiauLegalGate(
              scope: scope,
              documents: docs,
              storage: store,
              onOpenLink: (_) async => true,
              onUseAsGuest: () => setState(() => scope = null),
              child: MiauWelcome(
                title: 'App consumidor',
                description: 'Sem conta por padrão.',
                primaryAction: MiauWelcomeAction(
                  label: 'Entrar na conta de teste',
                  onPressed: () async {
                    final state = await account.signInWithPassword(
                      'demo@example.com',
                      'fixture-password',
                    );
                    setState(() {
                      scope = (
                        appId: 'com.example.demo',
                        accountId: state.account!.id,
                      );
                    });
                  },
                ),
                secondaryActions: [
                  MiauWelcomeAction(
                    label: 'Checar atualização',
                    onPressed: () async {
                      final checked = await update.check(manual: true);
                      setState(() => result = checked);
                    },
                  ),
                  if (result?.release != null)
                    MiauWelcomeAction(
                      label: 'Abrir APK',
                      onPressed: () async {
                        await update.openApk(result!);
                      },
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    expect(find.text('App consumidor'), findsOneWidget);
    expect(store.reads, 0);
    expect(fetched, isNull);
    expect(launched, isNull);

    await tester.tap(find.text('Entrar na conta de teste'));
    await tester.pumpAndSettle();
    expect(find.text('App consumidor'), findsNothing);
    for (final key in [
      'miau-legal-terms',
      'miau-legal-privacy',
      'miau-legal-continue',
    ]) {
      final target = find.byKey(ValueKey(key));
      await tester.ensureVisible(target);
      await tester.tap(target);
      await tester.pumpAndSettle();
    }
    expect(store.records.keys.single.accountId, 'fake-subject-42');
    expect(store.records.values.single.currentFor(docs), isTrue);
    expect(find.text('App consumidor'), findsOneWidget);

    await tester.tap(find.text('Checar atualização'));
    await tester.pumpAndSettle();
    expect(fetched?.host, 'github.com');
    expect(launched, isNull);
    await tester.tap(find.text('Abrir APK'));
    await tester.pumpAndSettle();
    expect(launched?.path, '/miau-demo/demo/releases/download/v1.1.0/demo.apk');
  });
}
