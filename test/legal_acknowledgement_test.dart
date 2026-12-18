import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:miau_sdk/src/privacy/legal_acknowledgement.dart';

final _docs = MiauLegalDocuments(
  termsVersion: '2026-01',
  termsUrl: Uri.https('app.example', '/termos'),
  privacyVersion: '2026-02',
  privacyUrl: Uri.https('app.example', '/privacidade'),
);
const _a = (appId: 'treino', accountId: 'alpha');
const _b = (appId: 'treino', accountId: 'beta');
final _savedAt = DateTime.utc(2026, 11, 12);
final _existing = MiauLegalRecord(
  termsVersion: _docs.termsVersion,
  termsAcceptedAt: _savedAt,
  privacyVersion: _docs.privacyVersion,
  privacyAcknowledgedAt: _savedAt,
);

class _Store implements MiauLegalStorage {
  final records = <MiauLegalScope, MiauLegalRecord>{};
  final reads = <MiauLegalScope>[];
  final writes = <MiauLegalScope>[];
  bool readFailure = false, writeFailure = false;
  Completer<void>? defer;

  @override
  Future<MiauLegalRecord?> read(MiauLegalScope scope) async {
    reads.add(scope);
    if (readFailure) throw StateError('Offline');
    return records[scope];
  }

  @override
  Future<void> write(MiauLegalScope scope, MiauLegalRecord record) async {
    writes.add(scope);
    if (writeFailure) throw StateError('Not written');
    await defer?.future;
    records[scope] = record;
  }
}

Finder get _terms => find.byKey(const ValueKey('miau-legal-terms'));
Finder get _privacy => find.byKey(const ValueKey('miau-legal-privacy'));
Finder get _submit => find.byKey(const ValueKey('miau-legal-continue'));

Future<void> _press(WidgetTester tester, Finder item) async {
  await tester.ensureVisible(item);
  await tester.tap(item);
  await tester.pumpAndSettle();
}

Future<void> _gate(
  WidgetTester tester,
  _Store store, {
  MiauLegalScope? account,
  MiauLegalDocuments? documents,
  VoidCallback? onGuest,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: MiauLegalGate(
          scope: account,
          documents: documents ?? _docs,
          storage: store,
          onOpenLink: (_) async => true,
          onUseAsGuest: onGuest ?? () {},
          child: const Text('Conteúdo do app'),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  test('persists distinct document versions and timestamps in JSON', () {
    final record = MiauLegalRecord.fromJson(_existing.toJson());
    expect(record.currentFor(_docs), true);
    expect(record.termsAcceptedAt, _savedAt);
    expect(record.privacyAcknowledgedAt, _savedAt);
    expect(
      () => MiauLegalDocuments(
        termsVersion: '1',
        termsUrl: Uri.parse('http://app.example/termos'),
        privacyVersion: '1',
        privacyUrl: _docs.privacyUrl,
      ),
      throwsArgumentError,
    );
  });

  testWidgets(
    'signup previews both links without checking boxes or bundling consent',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 640);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPhysicalSize);
      final links = <Uri>[];
      final records = <MiauLegalRecord>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: const TextScaler.linear(1.35)),
                child: MiauLegalForm(
                  documents: _docs,
                  onOpenLink: (uri) async {
                    links.add(uri);
                    return true;
                  },
                  onSubmit: (record) async => records.add(record),
                  onCancel: () {},
                  now: () => _savedAt,
                ),
              ),
            ),
          ),
        ),
      );
      await _press(tester, find.text('Abrir Termos de Uso · 2026-01'));
      await _press(tester, find.text('Abrir Aviso de Privacidade · 2026-02'));
      expect(links, [_docs.termsUrl, _docs.privacyUrl]);
      expect(tester.widget<CheckboxListTile>(_terms).value, false);
      expect(tester.widget<CheckboxListTile>(_privacy).value, false);
      expect(tester.widget<FilledButton>(_submit).onPressed, isNull);
      await _press(tester, _terms);
      expect(tester.widget<FilledButton>(_submit).onPressed, isNull);
      await _press(tester, _privacy);
      await _press(tester, _submit);
      expect(records.single.toJson(), _existing.toJson());
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('guest skips storage, accounts and app scopes stay separate', (
    tester,
  ) async {
    final store = _Store()..records[_a] = _existing;
    await _gate(tester, store);
    expect(find.text('Conteúdo do app'), findsOneWidget);
    expect(store.reads, isEmpty);

    await _gate(tester, store, account: _a);
    expect(find.text('Conteúdo do app'), findsOneWidget);
    await _gate(tester, store, account: _b);
    expect(find.text('Conteúdo do app'), findsNothing);
    expect(find.byType(MiauLegalForm), findsOneWidget);
    await _press(tester, _terms);
    await _press(tester, _privacy);
    await _press(tester, _submit);
    expect(store.writes, [_b]);
    expect(find.text('Conteúdo do app'), findsOneWidget);
    await _gate(tester, store, account: (appId: 'croche', accountId: 'alpha'));
    expect(find.byType(MiauLegalForm), findsOneWidget);
    expect(store.records[_a], same(_existing));
  });

  testWidgets('version refresh only asks again for the changed document', (
    tester,
  ) async {
    final store = _Store()..records[_a] = _existing;
    await _gate(tester, store, account: _a);
    final changed = MiauLegalDocuments(
      termsVersion: _docs.termsVersion,
      termsUrl: _docs.termsUrl,
      privacyVersion: '2027-01',
      privacyUrl: _docs.privacyUrl,
    );
    await _gate(tester, store, account: _a, documents: changed);
    expect(tester.widget<CheckboxListTile>(_terms).value, true);
    expect(tester.widget<CheckboxListTile>(_privacy).value, false);
    await _press(tester, _privacy);
    await _press(tester, _submit);
    expect(store.records[_a]!.termsAcceptedAt, _savedAt);
    expect(store.records[_a]!.privacyVersion, '2027-01');
    expect(find.text('Conteúdo do app'), findsOneWidget);
  });

  testWidgets('read/write failures do not bypass gate; retry or use as guest', (
    tester,
  ) async {
    final store = _Store()..readFailure = true;
    var guest = 0;
    await _gate(tester, store, account: _a, onGuest: () => guest++);
    expect(find.text('Conteúdo do app'), findsNothing);
    await _press(tester, find.text('Usar sem conta'));
    expect(guest, 1);
    store.readFailure = false;
    store.writeFailure = true;
    await _press(tester, find.text('Tentar novamente'));
    await _press(tester, _terms);
    await _press(tester, _privacy);
    await _press(tester, _submit);
    expect(
      find.text('Não foi possível guardar o registro. Tente novamente.'),
      findsOneWidget,
    );
    expect(find.text('Conteúdo do app'), findsNothing);
    expect(store.records, isEmpty);
    store.writeFailure = false;
    await _press(tester, _submit);
    expect(find.text('Conteúdo do app'), findsOneWidget);
  });

  testWidgets('late write from old account cannot unlock new scope', (
    tester,
  ) async {
    final store = _Store()..defer = Completer<void>();
    await _gate(tester, store, account: _a);
    await _press(tester, _terms);
    await _press(tester, _privacy);
    await _press(tester, _submit);
    await _gate(tester, store, account: _b);
    store.defer!.complete();
    await tester.pumpAndSettle();
    expect(store.writes, [_a]);
    expect(store.records.keys, [_a]);
    expect(find.text('Conteúdo do app'), findsNothing);
    expect(tester.widget<CheckboxListTile>(_terms).value, false);
  });
  testWidgets('a slow prior-version write cannot overwrite newer choices', (
    tester,
  ) async {
    final pending = Completer<void>();
    final store = _Store()..defer = pending;
    await _gate(tester, store, account: _a);
    await _press(tester, _terms);
    await _press(tester, _privacy);
    await _press(tester, _submit);
    final changed = MiauLegalDocuments(
      termsVersion: '2027-01',
      termsUrl: _docs.termsUrl,
      privacyVersion: _docs.privacyVersion,
      privacyUrl: _docs.privacyUrl,
    );
    await _gate(tester, store, account: _a, documents: changed);
    await _press(tester, _terms);
    await _press(tester, _privacy);
    await _press(tester, _submit);
    expect(store.writes, [_a]);
    store.defer = null;
    pending.complete();
    await tester.pumpAndSettle();
    expect(store.writes, [_a, _a]);
    expect(store.records[_a]!.termsVersion, '2027-01');
    expect(find.text('Conteúdo do app'), findsOneWidget);
  });
}
