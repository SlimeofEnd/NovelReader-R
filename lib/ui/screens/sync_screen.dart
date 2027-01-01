import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/backup.dart';
import '../../state/app_controller.dart';
import '../../theme/app_theme.dart';
import '../widgets/pill_app_bar.dart';

/// Optional encrypted cross-device sync & backup screen (AES-256-GCM + PBKDF2).
/// Works with zero account wall: export/import encrypted bundles via clipboard
/// OR sync against any self-hosted HTTPS / LAN WebDAV or JSON endpoint.
class CrossDeviceSyncScreen extends StatefulWidget {
  const CrossDeviceSyncScreen({super.key, required this.controller});
  final AppController controller;

  @override
  State<CrossDeviceSyncScreen> createState() => _CrossDeviceSyncScreenState();
}

class _CrossDeviceSyncScreenState extends State<CrossDeviceSyncScreen> {
  final _passphraseCtrl = TextEditingController();
  final _endpointCtrl = TextEditingController();
  final _authCtrl = TextEditingController();
  final _bundleCtrl = TextEditingController();
  RestoreMode _mode = RestoreMode.merge;
  bool _busy = false;
  String? _status;

  @override
  void dispose() {
    _passphraseCtrl.dispose();
    _endpointCtrl.dispose();
    _authCtrl.dispose();
    _bundleCtrl.dispose();
    super.dispose();
  }

  Future<void> _exportEncrypted() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _status = null;
    });
    try {
      final envelope = await widget.controller.exportEncryptedBackup(
        _passphraseCtrl.text,
      );
      _bundleCtrl.text = envelope;
      await Clipboard.setData(ClipboardData(text: envelope));
      if (!mounted) return;
      setState(() {
        _status = 'Encrypted AES-256-GCM bundle generated & copied to clipboard.';
      });
    } catch (e) {
      if (mounted) setState(() => _status = 'Export failed: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _importEncrypted() async {
    if (_busy) return;
    final payload = _bundleCtrl.text.trim();
    if (payload.isEmpty) {
      setState(() => _status = 'Paste an encrypted sync bundle first.');
      return;
    }
    setState(() {
      _busy = true;
      _status = null;
    });
    try {
      await widget.controller.importEncryptedBackup(
        payload,
        passphrase: _passphraseCtrl.text,
        mode: _mode,
      );
      if (!mounted) return;
      setState(() {
        _status = 'Decrypted and ${_mode == RestoreMode.merge ? 'merged' : 'restored'} library successfully.';
      });
    } catch (e) {
      if (mounted) setState(() => _status = 'Import failed: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pushEndpoint() async {
    if (_busy) return;
    final uri = Uri.tryParse(_endpointCtrl.text.trim());
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      setState(() => _status = 'Enter a valid HTTPS (or LAN HTTP) endpoint URL.');
      return;
    }
    setState(() {
      _busy = true;
      _status = null;
    });
    try {
      await widget.controller.pushEncryptedSync(
        endpoint: uri,
        passphrase: _passphraseCtrl.text,
        authHeader: _authCtrl.text.trim().isEmpty ? null : _authCtrl.text.trim(),
      );
      if (!mounted) return;
      setState(() => _status = 'Uploaded encrypted snapshot to ${uri.host}.');
    } catch (e) {
      if (mounted) setState(() => _status = 'Upload failed: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pullEndpoint() async {
    if (_busy) return;
    final uri = Uri.tryParse(_endpointCtrl.text.trim());
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      setState(() => _status = 'Enter a valid HTTPS (or LAN HTTP) endpoint URL.');
      return;
    }
    setState(() {
      _busy = true;
      _status = null;
    });
    try {
      await widget.controller.pullEncryptedSync(
        endpoint: uri,
        passphrase: _passphraseCtrl.text,
        mode: _mode,
        authHeader: _authCtrl.text.trim().isEmpty ? null : _authCtrl.text.trim(),
      );
      if (!mounted) return;
      setState(() => _status = 'Downloaded, decrypted, and synced from ${uri.host}.');
    } catch (e) {
      if (mounted) setState(() => _status = 'Download failed: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = ReaderThemePalette.resolve(
      widget.controller.settings,
      systemBrightness: MediaQuery.platformBrightnessOf(context),
    );
    return Scaffold(
      backgroundColor: palette.background,
      body: SafeArea(
        child: Column(
          children: [
            PillAppBar(title: 'Cross-device sync', palette: palette),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
                children: [
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: palette.surfaceElevated,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: palette.border),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.lock_outline_rounded,
                            color: palette.accent, size: 20),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Optional end-to-end encrypted sync (AES-256-GCM + PBKDF2). '
                            'Your reading library, progress, highlights, and bookmarks are encrypted on this device before leaving it. No account required.',
                            style: TextStyle(
                              color: palette.mutedText,
                              fontSize: 12.5,
                              height: 1.45,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: _passphraseCtrl,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Sync passphrase (min 4 characters)',
                      prefixIcon: Icon(Icons.key_rounded),
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Text('Import mode: ',
                          style: TextStyle(fontWeight: FontWeight.w600)),
                      const SizedBox(width: 8),
                      ChoiceChip(
                        label: const Text('Merge'),
                        selected: _mode == RestoreMode.merge,
                        onSelected: (_) =>
                            setState(() => _mode = RestoreMode.merge),
                      ),
                      const SizedBox(width: 8),
                      ChoiceChip(
                        label: const Text('Replace'),
                        selected: _mode == RestoreMode.replace,
                        onSelected: (_) =>
                            setState(() => _mode = RestoreMode.replace),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    'Encrypted bundle (offline transfer)',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _bundleCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      hintText: 'Paste encrypted JSON bundle here...',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _busy ? null : _exportEncrypted,
                          icon: const Icon(Icons.enhanced_encryption_outlined,
                              size: 17),
                          label: const Text('Encrypt & copy'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _busy ? null : _importEncrypted,
                          icon: const Icon(Icons.lock_open_rounded, size: 17),
                          label: const Text('Decrypt & apply'),
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 32),
                  const Text(
                    'Self-hosted HTTPS / LAN endpoint (optional)',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14.5),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Works with WebDAV or any server accepting HTTP PUT/GET of JSON. Remote URLs require HTTPS.',
                    style: TextStyle(color: palette.mutedText, fontSize: 12),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _endpointCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Sync URL',
                      hintText: 'https://your-server.example/novelreader-sync.json',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _authCtrl,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Optional Authorization header',
                      hintText: 'Bearer ... or Basic ...',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: _busy ? null : _pushEndpoint,
                          icon: const Icon(Icons.cloud_upload_outlined, size: 18),
                          label: const Text('Push sync'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: _busy ? null : _pullEndpoint,
                          icon:
                              const Icon(Icons.cloud_download_outlined, size: 18),
                          label: const Text('Pull sync'),
                        ),
                      ),
                    ],
                  ),
                  if (_busy) ...[
                    const SizedBox(height: 16),
                    const LinearProgressIndicator(),
                  ],
                  if (_status != null) ...[
                    const SizedBox(height: 14),
                    Text(
                      _status!,
                      style: TextStyle(
                        color: palette.accent,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
