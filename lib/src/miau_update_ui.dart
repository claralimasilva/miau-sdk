import 'package:material_ui/material_ui.dart';

import 'miau_update.dart';

/// Use one instance per [client] and call after the first frame or on resume.
/// Persist the supplied keys locally so a restart doesn't repeat an alert.
class MiauUpdateNotice {
  MiauUpdateNotice({
    required this.client,
    required this.wasShown,
    required this.markShown,
  });

  final MiauUpdateClient client;
  final Future<bool> Function(String key) wasShown;
  final Future<void> Function(String key) markShown;

  final _inProgress = <MiauUpdateChannel>{};
  final _shown = <String>{};

  Future<void> checkAndNotify(
    Future<bool> Function(MiauUpdateRelease release) show, {
    MiauUpdateChannel channel = MiauUpdateChannel.official,
  }) async {
    if (!_inProgress.add(channel)) return;
    try {
      final result = await client.check(channel: channel);
      final release = result.release;
      if (result.status != MiauUpdateStatus.available || release == null) {
        return;
      }
      final key =
          'miau-update:${client.config.packageName}:${channel.name}:'
          '${release.version}:${release.versionCode ?? 'legacy'}';
      if (_shown.contains(key) || await wasShown(key) || !await show(release)) {
        return;
      }
      _shown.add(key);
      await markShown(key);
    } catch (_) {
      // An unavailable network or local store must not block the app.
    } finally {
      _inProgress.remove(channel);
    }
  }
}

/// Optional Settings for side-loaded Android apps. No browser fallback.
class MiauUpdateSettings extends StatefulWidget {
  const MiauUpdateSettings({
    super.key,
    required this.client,
    this.channel = MiauUpdateChannel.official,
  });

  final MiauUpdateClient client;
  final MiauUpdateChannel channel;

  @override
  State<MiauUpdateSettings> createState() => _MiauUpdateSettingsState();
}

class _MiauUpdateSettingsState extends State<MiauUpdateSettings> {
  MiauUpdateResult? _result;
  String? _installedVersion;
  bool _busy = true;
  bool _opening = false;
  bool _openFailed = false;
  double? _progress;
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _check();
  }

  @override
  void didUpdateWidget(MiauUpdateSettings oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.client != widget.client ||
        oldWidget.channel != widget.channel) {
      _result = null;
      _installedVersion = null;
      _opening = false;
      _openFailed = false;
      _busy = true;
      _check();
    }
  }

  Future<void> _check({bool manual = false}) async {
    final generation = ++_generation;
    if (manual) {
      setState(() {
        _busy = true;
        _openFailed = false;
      });
    }
    final result = await widget.client.check(
      manual: manual,
      channel: widget.channel,
    );
    if (!mounted || generation != _generation) return;
    setState(() {
      _result = result;
      _installedVersion = result.installedVersion ?? _installedVersion;
      _busy = false;
    });
  }

  Future<void> _open(MiauUpdateResult result) async {
    final generation = _generation;
    setState(() {
      _opening = true;
      _openFailed = false;
      _progress = null;
    });
    final opened = await widget.client.downloadAndInstall(
      result,
      onProgress: (progress) {
        if (mounted && generation == _generation) {
          setState(() => _progress = progress);
        }
      },
    );
    if (!mounted || generation != _generation) return;
    setState(() {
      _openFailed = !opened;
      _opening = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final result = _result;
    if (!widget.client.canCheck(channel: widget.channel) ||
        result?.status == MiauUpdateStatus.unsupported) {
      return const SizedBox.shrink();
    }
    final latest = result?.latestVersion ?? 'Não foi possível consultar';
    final canDownload = widget.client.canDownloadInApp;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        OutlinedButton(
          onPressed: _busy || _opening ? null : () => _check(manual: true),
          child: Text(_busy ? 'Verificando…' : 'Verificar atualização'),
        ),
        Text('Versão instalada: ${_installedVersion ?? '—'}'),
        if (!_busy) Text('Versão mais recente: $latest'),
        if (!_busy && result?.status == MiauUpdateStatus.available)
          if (canDownload)
            FilledButton(
              onPressed: _opening ? null : () => _open(result!),
              child: const Text('Atualizar'),
            )
          else
            const Text('Download dentro do app indisponível.'),
        if (_opening) ...[
          Text(
            _progress == null
                ? 'Baixando atualização…'
                : 'Baixando atualização… ${(_progress! * 100).round()}%',
          ),
          LinearProgressIndicator(value: _progress),
        ],
        if (_openFailed)
          const Text('Não foi possível baixar ou instalar. Tente novamente.'),
      ],
    );
  }
}
