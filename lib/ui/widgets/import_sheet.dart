import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/settings.dart';
import '../../state/app_controller.dart';
import '../../theme/app_theme.dart';
import '../screens/free_audiobooks_screen.dart';
import '../screens/free_classics_screen.dart';
import '../screens/free_comics_screen.dart';
import '../screens/in_app_browser_screen.dart';
import '../screens/reader_screen.dart';
import 'public_domain_sheet.dart';

enum _AddStep { hub, webNovel, bookOrFile, quickPasteTxt }

/// Floating multi-step Add / Import card matching the reference layout:
/// Step 1 ("What are you adding?") → Step 2 ("Add Novel") / Step 3 ("Book or file").
Future<void> showAddImportSheet(
  BuildContext context,
  AppController controller, {
  String initialUrl = '',
  String? sourceHint,
  bool startInBookStep = false,
  VoidCallback? onOpenChanged,
}) async {
  onOpenChanged?.call();
  try {
    await showDialog<void>(
      context: context,
      barrierColor: Colors.black.withValues(alpha: 0.62),
      builder: (ctx) => _AddImportCardDialog(
        controller: controller,
        initialUrl: initialUrl,
        sourceHint: sourceHint,
        startInBookStep: startInBookStep,
        outerContext: context,
      ),
    );
  } finally {
    onOpenChanged?.call();
  }
}

class _AddImportCardDialog extends StatefulWidget {
  const _AddImportCardDialog({
    required this.controller,
    required this.initialUrl,
    required this.sourceHint,
    required this.startInBookStep,
    required this.outerContext,
  });

  final AppController controller;
  final String initialUrl;
  final String? sourceHint;
  final bool startInBookStep;
  final BuildContext outerContext;

  @override
  State<_AddImportCardDialog> createState() => _AddImportCardDialogState();
}

class _AddImportCardDialogState extends State<_AddImportCardDialog> {
  late _AddStep _step;
  late final TextEditingController _urlCtrl;
  final TextEditingController _txtTitleCtrl = TextEditingController();
  final TextEditingController _txtBodyCtrl = TextEditingController();
  bool _busy = false;
  String? _errorMsg;

  @override
  void initState() {
    super.initState();
    _urlCtrl = TextEditingController(text: widget.initialUrl);
    if (widget.startInBookStep) {
      _step = _AddStep.bookOrFile;
    } else if (widget.sourceHint != null) {
      _step = _AddStep.webNovel;
    } else {
      _step = _AddStep.hub;
    }
  }

  @override
  void dispose() {
    _urlCtrl.dispose();
    _txtTitleCtrl.dispose();
    _txtBodyCtrl.dispose();
    super.dispose();
  }

  void _maybeOpen(String novelId) {
    if (!widget.controller.settings.openBookAfterImport) return;
    Navigator.of(widget.outerContext).push(
      MaterialPageRoute(
        builder: (_) => ReaderScreen(
          controller: widget.controller,
          novelId: novelId,
        ),
      ),
    );
  }

  void _showCatalogInfo(String title, String body) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(body, style: const TextStyle(height: 1.45)),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Got it'),
          ),
        ],
      ),
    );
  }

  void _openDiscoverTab() {
    final idx = widget.controller.settings.visibleTabs.indexOf(AppTabId.discover);
    Navigator.pop(context);
    if (idx >= 0) {
      widget.controller.setTabIndex(idx);
    }
  }

  Future<void> _pasteAndOrFetch({bool autoFetch = false}) async {
    final messenger = ScaffoldMessenger.of(widget.outerContext);
    var url = _urlCtrl.text.trim();
    if (url.isEmpty) {
      final clip = await Clipboard.getData(Clipboard.kTextPlain);
      if (clip?.text != null && clip!.text!.trim().isNotEmpty) {
        url = clip.text!.trim();
        setState(() => _urlCtrl.text = url);
      } else if (!autoFetch) {
        url = 'demo://signal-horizon';
        setState(() => _urlCtrl.text = url);
      }
    }
    if (url.isEmpty) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Copy a URL or try demo://signal-horizon.'),
        ),
      );
      return;
    }
    setState(() {
      _busy = true;
      _errorMsg = null;
    });
    try {
      final res = await widget.controller.importWebNovelUrl(url);
      if (!mounted) return;
      Navigator.pop(context);
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Added "${res.novel.title}" (${res.novel.chapters.length} chapters).',
          ),
        ),
      );
      _maybeOpen(res.novel.id);
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _errorMsg = e.toString();
        });
      }
    }
  }

  Future<void> _pickFile() async {
    final messenger = ScaffoldMessenger.of(widget.outerContext);
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: const ['epub', 'txt'],
      );
      if (file == null) return;
      final bytes = await file.xFile.readAsBytes();
      final name = file.name;
      if (name.toLowerCase().endsWith('.epub')) {
        final imported = widget.controller.importEpubBytes(
          bytes,
          fallbackTitle: name,
        );
        if (!mounted) return;
        Navigator.pop(context);
        messenger.showSnackBar(
          SnackBar(content: Text('Imported EPUB "${imported.title}".')),
        );
        _maybeOpen(imported.id);
      } else {
        final text = utf8.decode(bytes, allowMalformed: true);
        final imported = widget.controller.importTxtContent(
          text,
          title: name.replaceAll(RegExp(r'\.txt$', caseSensitive: false), ''),
        );
        if (!mounted) return;
        Navigator.pop(context);
        messenger.showSnackBar(
          SnackBar(content: Text('Imported TXT "${imported.title}".')),
        );
        _maybeOpen(imported.id);
      }
    } catch (e) {
      if (mounted) setState(() => _errorMsg = 'File import failed: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = ReaderThemePalette.resolve(
      widget.controller.settings,
      systemBrightness: MediaQuery.platformBrightnessOf(context),
    );
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Align(
      alignment: Alignment.bottomCenter,
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 40, 16, bottomInset > 0 ? bottomInset + 16 : 92),
        child: Material(
          color: palette.surface,
          borderRadius: BorderRadius.circular(24),
          clipBehavior: Clip.antiAlias,
          child: Container(
            constraints: BoxConstraints(
              maxWidth: 440,
              maxHeight: MediaQuery.of(context).size.height * 0.78,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(24),
              border: Border.all(color: palette.border),
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 22),
              child: switch (_step) {
                _AddStep.hub => _buildHub(palette),
                _AddStep.webNovel => _buildWebNovelStep(palette),
                _AddStep.bookOrFile => _buildBookOrFileStep(palette),
                _AddStep.quickPasteTxt => _buildQuickPasteStep(palette),
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(
    ReaderThemePalette palette, {
    required String eyebrow,
    required String title,
    VoidCallback? onBack,
  }) =>
      Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (onBack != null) ...[
            InkWell(
              customBorder: const CircleBorder(),
              onTap: onBack,
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: palette.surfaceElevated,
                  border: Border.all(color: palette.border),
                ),
                child: Icon(Icons.arrow_back_rounded, size: 19, color: palette.text),
              ),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  eyebrow,
                  style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: 10.5,
                    letterSpacing: 1.5,
                    color: palette.mutedText,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  title,
                  style: TextStyle(
                    fontFamily: 'serif',
                    fontSize: 23,
                    fontWeight: FontWeight.w500,
                    color: palette.text,
                  ),
                ),
              ],
            ),
          ),
        ],
      );

  Widget _urlPasteField(ReaderThemePalette palette, String hint) => Container(
        padding: const EdgeInsets.fromLTRB(14, 4, 6, 4),
        decoration: BoxDecoration(
          color: palette.background,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: palette.border),
        ),
        child: Row(
          children: [
            Icon(Icons.link_rounded, size: 18, color: palette.mutedText),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: _urlCtrl,
                decoration: InputDecoration(
                  hintText: hint,
                  hintStyle: TextStyle(color: palette.mutedText, fontSize: 14),
                  border: InputBorder.none,
                  isDense: true,
                ),
                onSubmitted: (_) => _pasteAndOrFetch(autoFetch: true),
              ),
            ),
            const SizedBox(width: 6),
            InkWell(
              borderRadius: BorderRadius.circular(18),
              onTap: _busy ? null : () => _pasteAndOrFetch(),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: palette.accent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: palette.accent.withValues(alpha: 0.5)),
                ),
                child: _busy
                    ? SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: palette.accent,
                        ),
                      )
                    : Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.content_paste_rounded,
                              size: 14, color: palette.accent),
                          const SizedBox(width: 5),
                          Text(
                            _urlCtrl.text.trim().isEmpty ? 'Paste' : 'Add',
                            style: TextStyle(
                              color: palette.accent,
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ],
        ),
      );

  Widget _buildHub(ReaderThemePalette palette) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeader(palette, eyebrow: 'LIBRARY', title: 'What are you adding?'),
          const SizedBox(height: 16),
          _urlPasteField(palette, 'Paste any link'),
          if (_errorMsg != null) ...[
            const SizedBox(height: 8),
            Text(_errorMsg!, style: const TextStyle(color: Colors.redAccent, fontSize: 12)),
          ],
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: _choiceCard(
                  palette,
                  icon: Icons.travel_explore_rounded,
                  title: 'Web novel',
                  subtitle: 'Pick a source, search them all, or open a site',
                  onTap: () => setState(() => _step = _AddStep.webNovel),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _choiceCard(
                  palette,
                  icon: Icons.menu_book_rounded,
                  title: 'Book or file',
                  subtitle: 'EPUB, TXT, PDF, comics & audiobooks',
                  onTap: () => setState(() => _step = _AddStep.bookOrFile),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          _centeredDividerLabel('FREE TO READ', palette),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _quickPill(
                  palette,
                  Icons.account_balance_outlined,
                  'Classics',
                  () => _showCatalogInfo(
                    'Free Classics (Project Gutenberg)',
                    'The public-domain catalog adapter is registered in the Adapter Hub. Paste any supported EPUB/TXT URL or import downloaded public-domain books right now.',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _quickPill(
                  palette,
                  Icons.headphones_outlined,
                  'Audiobooks',
                  () => _showCatalogInfo(
                    'Free Audiobooks (LibriVox)',
                    'M4B/MP3 audiobook playback shares the clean-room sleep timer and ambience engine. Native audio codec adapter wiring is queued in the Adapter Hub.',
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _quickPill(
                  palette,
                  Icons.dashboard_outlined,
                  'Comics',
                  () => _showCatalogInfo(
                    'Free Comics (CBZ / CBR)',
                    'Open-license comic catalogs (e.g., Pepper&Carrot) and CBZ/CBR/CBT readers are defined in extension_adapters.dart.',
                  ),
                ),
              ),
            ],
          ),
        ],
      );

  Widget _buildWebNovelStep(ReaderThemePalette palette) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeader(
            palette,
            eyebrow: 'LIBRARY',
            title: widget.sourceHint != null
                ? 'Add from ${widget.sourceHint}'
                : 'Add Novel',
            onBack: () => setState(() {
              _step = _AddStep.hub;
              _errorMsg = null;
            }),
          ),
          const SizedBox(height: 16),
          _urlPasteField(palette, 'Paste novel URL or demo://...'),
          if (_errorMsg != null) ...[
            const SizedBox(height: 8),
            Text(_errorMsg!, style: const TextStyle(color: Colors.redAccent, fontSize: 12)),
          ],
          const SizedBox(height: 18),
          _centeredDividerLabel('OR START HERE', palette),
          const SizedBox(height: 8),
          _actionRow(
            palette,
            icon: Icons.dns_outlined,
            title: 'Pick a Source',
            subtitle: 'Browse directory & star favorites',
            onTap: _openDiscoverTab,
          ),
          _actionRow(
            palette,
            icon: Icons.search_rounded,
            title: 'Search novels',
            subtitle: 'Open Discover directory search',
            onTap: _openDiscoverTab,
          ),
          _actionRow(
            palette,
            icon: Icons.travel_explore_rounded,
            title: 'Open in-app browser',
            subtitle: 'Browse any site & add books directly',
            onTap: () {
              final url = _urlCtrl.text.trim().isNotEmpty
                  ? _urlCtrl.text.trim()
                  : 'demo://signal-horizon';
              Navigator.pop(context);
              Navigator.of(widget.outerContext).push(
                MaterialPageRoute(
                  builder: (_) => InAppBrowserScreen(
                    controller: widget.controller,
                    initialUrl: url,
                    sourceName: widget.sourceHint,
                  ),
                ),
              );
            },
          ),
        ],
      );

  Widget _buildBookOrFileStep(ReaderThemePalette palette) {
    final darkOnAccent = palette.accent.computeLuminance() > 0.35
        ? const Color(0xFF1A1510)
        : Colors.white;
    return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              InkWell(
                customBorder: const CircleBorder(),
                onTap: () => setState(() {
                  _step = _AddStep.hub;
                  _errorMsg = null;
                }),
                child: Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: palette.surfaceElevated,
                    border: Border.all(color: palette.border),
                  ),
                  child: Icon(Icons.chevron_left_rounded,
                      color: palette.text, size: 22),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: RichText(
                  text: TextSpan(
                    style: TextStyle(
                      fontFamily: 'serif',
                      fontSize: 25,
                      height: 1.08,
                      color: palette.text,
                      fontWeight: FontWeight.w500,
                    ),
                    children: [
                      const TextSpan(text: 'Add a book to\n'),
                      TextSpan(
                        text: 'your shelf',
                        style: TextStyle(
                          color: palette.accent,
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text('On this device',
              style: TextStyle(
                  color: palette.mutedText,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500)),
          const SizedBox(height: 8),
          InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: _pickFile,
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: palette.accent,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  Icon(Icons.menu_book_rounded, color: darkOnAccent, size: 22),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Pick a file',
                          style: TextStyle(
                            color: darkOnAccent,
                            fontSize: 15.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'EPUB or TXT on this device (PDF, MOBI, DOCX, CBZ/CBR adapters ready)',
                          style: TextStyle(
                            color: darkOnAccent.withValues(alpha: 0.8),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 6),
          _actionRow(
            palette,
            icon: Icons.folder_outlined,
            title: 'Import a folder',
            subtitle: 'Quick paste TXT or batch folder adapter',
            onTap: () => setState(() => _step = _AddStep.quickPasteTxt),
          ),
          _actionRow(
            palette,
            icon: Icons.link_rounded,
            title: 'Paste a link',
            subtitle: 'Direct novel or public feed URL',
            onTap: () => setState(() => _step = _AddStep.webNovel),
          ),
          const SizedBox(height: 10),
          Text('Free books',
              style: TextStyle(
                  color: palette.mutedText,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500)),
          const SizedBox(height: 4),
          _actionRow(
            palette,
            icon: Icons.menu_book_outlined,
            title: 'Free classics',
            subtitle: 'Browse & download Project Gutenberg EPUBs',
            onTap: () {
              Navigator.pop(context);
              Navigator.of(widget.outerContext).push(
                MaterialPageRoute(
                  builder: (_) => FreeClassicsScreen(
                    controller: widget.controller,
                  ),
                ),
              );
            },
          ),
          _actionRow(
            palette,
            icon: Icons.headphones_outlined,
            title: 'Free audiobooks',
            subtitle: 'LibriVox, read by volunteers',
            onTap: () {
              Navigator.pop(context);
              Navigator.of(widget.outerContext).push(
                MaterialPageRoute(
                  builder: (_) => FreeAudiobooksScreen(
                    controller: widget.controller,
                  ),
                ),
              );
            },
          ),
          _actionRow(
            palette,
            icon: Icons.dashboard_outlined,
            title: 'Free comics',
            subtitle: 'Pepper&Carrot, in your language',
            onTap: () {
              Navigator.pop(context);
              Navigator.of(widget.outerContext).push(
                MaterialPageRoute(
                  builder: (_) => FreeComicsScreen(
                    controller: widget.controller,
                  ),
                ),
              );
            },
          ),
          _actionRow(
            palette,
            icon: Icons.local_library_outlined,
            title: 'Public domain libraries',
            subtitle: 'Curated free-EPUB sources',
            onTap: () {
              Navigator.pop(context);
              showPublicDomainLibrariesSheet(
                widget.outerContext,
                widget.controller,
                palette,
              );
            },
          ),
          _actionRow(
            palette,
            icon: Icons.travel_explore_rounded,
            title: 'Browse the web',
            subtitle: 'Open any site in-app',
            onTap: () {
              Navigator.pop(context);
              Navigator.of(widget.outerContext).push(
                MaterialPageRoute(
                  builder: (_) => InAppBrowserScreen(
                    controller: widget.controller,
                    initialUrl: 'https://www.google.com',
                    sourceName: 'Web Browser',
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 10),
          Text('From a computer or a server',
              style: TextStyle(
                  color: palette.mutedText,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500)),
          const SizedBox(height: 4),
          _actionRow(
            palette,
            icon: Icons.laptop_rounded,
            title: 'From a computer',
            subtitle: 'Local Wi-Fi browser drop (planned adapter)',
            onTap: () => _showCatalogInfo(
              'Local Wi-Fi Drop',
              'Drop EPUB/TXT files directly from your computer browser on the same Wi-Fi network. Use the file picker or backup JSON in the meantime.',
            ),
          ),
          _actionRow(
            palette,
            icon: Icons.dns_rounded,
            title: 'Your library server',
            subtitle: 'Calibre, Komga, Kavita or OPDS address',
            onTap: () => _showCatalogInfo(
              'OPDS / Self-Hosted Server',
              'OPDS endpoint validation allows plain http:// only on private LAN/localhost and enforces HTTPS remotely (verified by unit tests).',
            ),
          ),
          const SizedBox(height: 10),
          Text(
            'Supported now · EPUB · TXT · web demo:// · on-device parser\nAdapter ready · PDF · MOBI · DOCX · CBZ/CBR · M4B · MP3',
            style: TextStyle(
              fontFamily: 'monospace',
              fontSize: 10.5,
              height: 1.45,
              color: palette.mutedText,
            ),
          ),
        ],
      );
  }

  Widget _buildQuickPasteStep(ReaderThemePalette palette) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildHeader(
            palette,
            eyebrow: 'BOOK OR FILE',
            title: 'Quick paste TXT',
            onBack: () => setState(() => _step = _AddStep.bookOrFile),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _txtTitleCtrl,
            decoration: const InputDecoration(
              labelText: 'Book title',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _txtBodyCtrl,
            maxLines: 5,
            decoration: const InputDecoration(
              labelText: 'Story text (splits on "Chapter N" headings)',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: () {
                final raw = _txtBodyCtrl.text.trim();
                if (raw.isEmpty) return;
                final imported = widget.controller.importTxtContent(
                  raw,
                  title: _txtTitleCtrl.text.trim().isEmpty
                      ? 'Pasted Story'
                      : _txtTitleCtrl.text.trim(),
                );
                final messenger = ScaffoldMessenger.of(widget.outerContext);
                Navigator.pop(context);
                messenger.showSnackBar(
                  SnackBar(
                    content: Text(
                      'Added "${imported.title}" (${imported.chapters.length} chapters).',
                    ),
                  ),
                );
                _maybeOpen(imported.id);
              },
              icon: const Icon(Icons.note_add_outlined),
              label: const Text('Save TXT Book'),
            ),
          ),
        ],
      );

  Widget _choiceCard(
    ReaderThemePalette palette, {
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) =>
      InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: palette.background,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: palette.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: palette.accent.withValues(alpha: 0.14),
                ),
                child: Icon(icon, color: palette.accent, size: 20),
              ),
              const SizedBox(height: 12),
              Text(
                title,
                style: TextStyle(
                  fontFamily: 'serif',
                  fontSize: 17,
                  fontWeight: FontWeight.w600,
                  color: palette.text,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 12,
                  color: palette.mutedText,
                  height: 1.35,
                ),
              ),
            ],
          ),
        ),
      );

  Widget _quickPill(
    ReaderThemePalette palette,
    IconData icon,
    String label,
    VoidCallback onTap,
  ) =>
      InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
          decoration: BoxDecoration(
            color: palette.background,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: palette.border),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 15, color: palette.text),
              const SizedBox(width: 5),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: palette.text,
                  ),
                ),
              ),
            ],
          ),
        ),
      );

  Widget _actionRow(
    ReaderThemePalette palette, {
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) =>
      InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 9),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: palette.accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, size: 19, color: palette.accent),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        color: palette.text,
                      ),
                    ),
                    Text(
                      subtitle,
                      style: TextStyle(fontSize: 12, color: palette.mutedText),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: palette.mutedText, size: 19),
            ],
          ),
        ),
      );

  Widget _centeredDividerLabel(String label, ReaderThemePalette palette) => Row(
        children: [
          Expanded(child: Divider(color: palette.border)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10),
            child: Text(
              label,
              style: TextStyle(
                fontFamily: 'monospace',
                fontSize: 10,
                letterSpacing: 1.4,
                color: palette.mutedText,
              ),
            ),
          ),
          Expanded(child: Divider(color: palette.border)),
        ],
      );
}
