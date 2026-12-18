import 'dart:async';

import 'package:material_ui/material_ui.dart';

/// One app's versioned documents. The app must provide the actual texts.
final class MiauLegalDocuments {
  MiauLegalDocuments({
    required this.termsVersion,
    required this.termsUrl,
    required this.privacyVersion,
    required this.privacyUrl,
  }) {
    for (final url in [termsUrl, privacyUrl]) {
      if (url.scheme != 'https' ||
          !url.hasAuthority ||
          url.host.isEmpty ||
          url.userInfo.isNotEmpty) {
        throw ArgumentError('Os documentos devem ter endereços HTTPS válidos.');
      }
    }
    if (termsVersion.trim().isEmpty || privacyVersion.trim().isEmpty) {
      throw ArgumentError('Cada documento precisa de uma versão.');
    }
  }

  final String termsVersion, privacyVersion;
  final Uri termsUrl, privacyUrl;
}

/// Use stable opaque account IDs, not email, and namespace by application.
typedef MiauLegalScope = ({String appId, String accountId});

/// This is a record of ToS acceptance and privacy notice acknowledgment,
/// not a blanket consent record or determination of a legal basis.
final class MiauLegalRecord {
  const MiauLegalRecord({
    required this.termsVersion,
    required this.termsAcceptedAt,
    required this.privacyVersion,
    required this.privacyAcknowledgedAt,
  });

  factory MiauLegalRecord.fromJson(Map<String, Object?> json) =>
      MiauLegalRecord(
        termsVersion: json['termsVersion'] as String,
        termsAcceptedAt: DateTime.parse(json['termsAcceptedAt'] as String)
            .toUtc(),
        privacyVersion: json['privacyVersion'] as String,
        privacyAcknowledgedAt: DateTime.parse(
          json['privacyAcknowledgedAt'] as String,
        ).toUtc(),
      );

  final String termsVersion, privacyVersion;
  final DateTime termsAcceptedAt, privacyAcknowledgedAt;

  bool acceptedTerms(MiauLegalDocuments documents) =>
      termsVersion == documents.termsVersion;

  bool acknowledgedPrivacy(MiauLegalDocuments documents) =>
      privacyVersion == documents.privacyVersion;

  bool currentFor(MiauLegalDocuments documents) =>
      acceptedTerms(documents) && acknowledgedPrivacy(documents);

  Map<String, Object> toJson() => {
    'termsVersion': termsVersion,
    'termsAcceptedAt': termsAcceptedAt.toUtc().toIso8601String(),
    'privacyVersion': privacyVersion,
    'privacyAcknowledgedAt': privacyAcknowledgedAt.toUtc().toIso8601String(),
  };
}

/// Implementations may use device-local storage. A save must complete only
/// after the write succeeds. Pass one stable store instance per app.
abstract interface class MiauLegalStorage {
  Future<MiauLegalRecord?> read(MiauLegalScope scope);
  Future<void> write(MiauLegalScope scope, MiauLegalRecord record);
}

typedef MiauLegalOpenLink = Future<bool> Function(Uri url);

/// Displays both required documents and independent controls before submit.
/// Optional marketing or data consent must be collected elsewhere.
class MiauLegalForm extends StatefulWidget {
  const MiauLegalForm({
    super.key,
    required this.documents,
    required this.onOpenLink,
    required this.onSubmit,
    required this.onCancel,
    this.previous,
    this.cancelLabel = 'Voltar',
    this.now,
  });

  final MiauLegalDocuments documents;
  final MiauLegalRecord? previous;
  final MiauLegalOpenLink onOpenLink;
  final Future<void> Function(MiauLegalRecord) onSubmit;
  final VoidCallback onCancel;
  final String cancelLabel;
  final DateTime Function()? now;

  @override
  State<MiauLegalForm> createState() => _MiauLegalFormState();
}

class _MiauLegalFormState extends State<MiauLegalForm> {
  bool _terms = false, _privacy = false, _busy = false;
  String? _error;
  int _generation = 0;

  bool get _savedTerms =>
      widget.previous?.acceptedTerms(widget.documents) ?? false;
  bool get _savedPrivacy =>
      widget.previous?.acknowledgedPrivacy(widget.documents) ?? false;

  @override
  void didUpdateWidget(covariant MiauLegalForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.documents.termsVersion != oldWidget.documents.termsVersion ||
        widget.documents.privacyVersion != oldWidget.documents.privacyVersion ||
        widget.previous != oldWidget.previous) {
      _generation++;
      _terms = _privacy = _busy = false;
      _error = null;
    }
  }

  Future<void> _open(Uri uri) async {
    final generation = _generation;
    var opened = false;
    try {
      opened = await widget.onOpenLink(uri);
    } catch (_) {
      // Keep acknowledgment unchecked; offer the same link again.
    }
    if (!mounted || generation != _generation || opened) return;
    setState(
      () => _error = 'Não foi possível abrir o documento. Tente novamente.',
    );
  }

  Future<void> _submit() async {
    if (_busy || !(_terms || _savedTerms) || !(_privacy || _savedPrivacy)) {
      return;
    }
    final generation = _generation;
    final at = (widget.now?.call() ?? DateTime.now()).toUtc();
    final record = MiauLegalRecord(
      termsVersion: widget.documents.termsVersion,
      termsAcceptedAt: _savedTerms ? widget.previous!.termsAcceptedAt : at,
      privacyVersion: widget.documents.privacyVersion,
      privacyAcknowledgedAt: _savedPrivacy
          ? widget.previous!.privacyAcknowledgedAt
          : at,
    );
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.onSubmit(record);
    } catch (_) {
      if (!mounted || generation != _generation) return;
      setState(
        () => _error = 'Não foi possível guardar o registro. Tente novamente.',
      );
    } finally {
      if (mounted && generation == _generation) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final documents = widget.documents;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Termos e privacidade',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              const Text(
                'Consulte os documentos antes de continuar com a conta.',
              ),
              TextButton.icon(
                onPressed: _busy
                    ? null
                    : () => unawaited(_open(documents.termsUrl)),
                icon: const Icon(Icons.open_in_new),
                label: Text('Abrir Termos de Uso · ${documents.termsVersion}'),
              ),
              CheckboxListTile(
                key: const ValueKey('miau-legal-terms'),
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                title: Text(
                  _savedTerms
                      ? 'Termos de Uso já aceitos'
                      : 'Aceito os Termos de Uso',
                ),
                value: _savedTerms || _terms,
                onChanged: _busy || _savedTerms
                    ? null
                    : (checked) => setState(() => _terms = checked == true),
              ),
              TextButton.icon(
                onPressed: _busy
                    ? null
                    : () => unawaited(_open(documents.privacyUrl)),
                icon: const Icon(Icons.open_in_new),
                label: Text(
                  'Abrir Aviso de Privacidade · ${documents.privacyVersion}',
                ),
              ),
              CheckboxListTile(
                key: const ValueKey('miau-legal-privacy'),
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                title: Text(
                  _savedPrivacy
                      ? 'Ciência do Aviso de Privacidade já registrada'
                      : 'Confirmo que tive acesso ao Aviso de Privacidade',
                ),
                value: _savedPrivacy || _privacy,
                onChanged: _busy || _savedPrivacy
                    ? null
                    : (checked) => setState(() => _privacy = checked == true),
              ),
              if (_error case final message?)
                Semantics(
                  liveRegion: true,
                  child: Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(message),
                  ),
                ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  TextButton(
                    onPressed: _busy ? null : widget.onCancel,
                    child: Text(widget.cancelLabel),
                  ),
                  FilledButton(
                    key: const ValueKey('miau-legal-continue'),
                    onPressed:
                        !_busy &&
                            (_savedTerms || _terms) &&
                            (_savedPrivacy || _privacy)
                        ? _submit
                        : null,
                    child: Text(_busy ? 'Guardando…' : 'Continuar'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Opt-in guard for features that require an account. Wrap only the account
/// area or remount it when [scope] or policy versions change. Null scope
/// is a guest and never reads or writes legal storage.
class MiauLegalGate extends StatefulWidget {
  const MiauLegalGate({
    super.key,
    required this.scope,
    required this.documents,
    required this.storage,
    required this.onOpenLink,
    required this.onUseAsGuest,
    required this.child,
  });

  final MiauLegalScope? scope;
  final MiauLegalDocuments documents;
  final MiauLegalStorage storage;
  final MiauLegalOpenLink onOpenLink;
  final VoidCallback onUseAsGuest;
  final Widget child;

  @override
  State<MiauLegalGate> createState() => _MiauLegalGateState();
}

class _MiauLegalGateState extends State<MiauLegalGate> {
  MiauLegalRecord? _record;
  final _writes = <(MiauLegalStorage, MiauLegalScope), Future<void>>{};
  bool _reading = false, _failed = false;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    unawaited(_read());
  }

  @override
  void didUpdateWidget(covariant MiauLegalGate oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.scope != oldWidget.scope ||
        !identical(widget.storage, oldWidget.storage) ||
        widget.documents.termsVersion != oldWidget.documents.termsVersion ||
        widget.documents.privacyVersion != oldWidget.documents.privacyVersion) {
      unawaited(_read());
    }
  }

  Future<void> _read() async {
    final generation = ++_generation;
    final scope = widget.scope;
    setState(() {
      _record = null;
      _failed = false;
      _reading = scope != null;
    });
    if (scope == null) return;
    try {
      final record = await widget.storage.read(scope);
      if (!mounted || generation != _generation) return;
      setState(() {
        _record = record;
        _reading = false;
      });
    } catch (_) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _reading = false;
        _failed = true;
      });
    }
  }

  Future<void> _write(MiauLegalScope scope, MiauLegalRecord record) async {
    final generation = _generation;
    final storage = widget.storage;
    final key = (storage, scope);
    final pending = _writes[key];
    // A stale write to this account must complete before a later-version
    // submit, even if documents are refreshed while the first write is pending.
    final active = () async {
      if (pending != null) {
        try {
          await pending;
        } catch (_) {
          // The earlier failure is reported by that submit, not this one.
        }
      }
      if (!mounted || generation != _generation || widget.scope != scope) {
        return;
      }
      await storage.write(scope, record);
      if (!mounted || generation != _generation || widget.scope != scope) {
        return;
      }
      setState(() => _record = record);
    }();
    _writes[key] = active;
    try {
      await active;
    } finally {
      if (identical(_writes[key], active)) _writes.remove(key);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scope = widget.scope;
    if (scope == null || (_record?.currentFor(widget.documents) ?? false)) {
      return widget.child;
    }
    if (_reading) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(
              semanticsLabel: 'Consultando registro dos documentos',
            ),
            TextButton(
              onPressed: widget.onUseAsGuest,
              child: const Text('Usar sem conta'),
            ),
          ],
        ),
      );
    }
    if (_failed) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Não foi possível consultar o registro dos documentos.',
              ),
              Wrap(
                children: [
                  TextButton(
                    onPressed: widget.onUseAsGuest,
                    child: const Text('Usar sem conta'),
                  ),
                  TextButton(
                    onPressed: _read,
                    child: const Text('Tentar novamente'),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    }
    return MiauLegalForm(
      key: ValueKey(scope),
      documents: widget.documents,
      previous: _record,
      cancelLabel: 'Usar sem conta',
      onCancel: widget.onUseAsGuest,
      onOpenLink: widget.onOpenLink,
      onSubmit: (record) => _write(scope, record),
    );
  }
}
