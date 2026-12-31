import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../models/annotations.dart';
import '../../models/novel.dart';
import '../../services/tts_engine.dart';
import '../../state/app_controller.dart';
import '../../theme/app_theme.dart';
import '../widgets/book_cover.dart';
import 'in_app_browser_screen.dart';
import 'listening_screen.dart';
import 'reader_screen.dart';

class NovelDetailScreen extends StatefulWidget {
  const NovelDetailScreen({
    super.key,
    required this.controller,
    required this.novelId,
  });

  final AppController controller;
  final String novelId;

  @override
  State<NovelDetailScreen> createState() => _NovelDetailScreenState();
}

class _NovelDetailScreenState extends State<NovelDetailScreen> {
  bool _reverseChapters = false;
  int _groupIndex = 0;
  bool _checkingUpdates = false;
  bool _downloading = false;
  int _downloadDone = 0;
  int _downloadTotal = 0;

  Future<void> _handleRefresh(Novel novel) async {
    if (_checkingUpdates) return;
    setState(() => _checkingUpdates = true);
    final url = novel.sourceUrl?.trim() ?? '';
    final isRemote = url.startsWith('http://') || url.startsWith('https://');
    if (isRemote) {
      final res = await widget.controller.refreshNovelFromSource(novel.id);
      if (!mounted) return;
      setState(() => _checkingUpdates = false);
      final msg = res.error != null
          ? 'Update check failed: ${res.error}'
          : (res.added > 0
              ? 'Fetched ${res.added} new chapter(s). Your position is preserved.'
              : 'Already up to date.');
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } else {
      final before = novel.chapters.length;
      widget.controller.checkUpdatesForNovel(novel.id);
      final after =
          widget.controller.novelById(novel.id)?.chapters.length ?? before;
      if (!mounted) return;
      setState(() => _checkingUpdates = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            after > before
                ? 'Fetched ${after - before} demo chapter(s). Your position is preserved.'
                : 'Already up to date.',
          ),
        ),
      );
    }
  }

  Future<void> _handleDownloadPending(Novel novel) async {
    if (_downloading) return;
    final pending = novel.chapters.where((c) {
      final url = c.sourceUrl ?? '';
      return (url.startsWith('http://') || url.startsWith('https://')) &&
          (!c.isDownloaded || c.paragraphs.isEmpty);
    }).length;
    if (pending == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('All chapters are already downloaded.')),
      );
      return;
    }
    setState(() {
      _downloading = true;
      _downloadDone = 0;
      _downloadTotal = pending > 25 ? 25 : pending;
    });
    final res = await widget.controller.downloadChaptersBatch(
      novel.id,
      limit: 25,
      onProgress: (done, total) {
        if (mounted) {
          setState(() {
            _downloadDone = done;
            _downloadTotal = total;
          });
        }
      },
    );
    if (!mounted) return;
    setState(() => _downloading = false);
    final suffix = res.failed > 0 ? ' (${res.failed} failed)' : '';
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Downloaded ${res.downloaded} chapter(s)$suffix.',
        ),
      ),
    );
  }

  void _openReader({int? chapterIndex}) {
    final novel = widget.controller.novelById(widget.novelId);
    if (novel == null) return;
    if (chapterIndex != null) {
      widget.controller.saveReadingPosition(
        novelId: novel.id,
        chapterIndex: chapterIndex,
        paragraphIndex: 0,
      );
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ReaderScreen(
          controller: widget.controller,
          novelId: novel.id,
        ),
      ),
    );
  }

  void _openFullCover(Novel novel) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        child: GestureDetector(
          onTap: () => Navigator.pop(ctx),
          child: Center(
            child: BookCover(
              novel: novel,
              width: 240,
              height: 344,
              showProgress: false,
            ),
          ),
        ),
      ),
    );
  }

  void _editMetadata(Novel novel) {
    final titleCtrl = TextEditingController(text: novel.title);
    final authorCtrl = TextEditingController(text: novel.author);
    final synCtrl = TextEditingController(text: novel.synopsis);
    final tagsCtrl = TextEditingController(text: novel.tags.join(', '));
    var status = novel.status;
    var rtl = novel.rtl;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Edit details'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(labelText: 'Title'),
                ),
                TextField(
                  controller: authorCtrl,
                  decoration: const InputDecoration(labelText: 'Author'),
                ),
                TextField(
                  controller: synCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'Synopsis'),
                ),
                TextField(
                  controller: tagsCtrl,
                  decoration: const InputDecoration(labelText: 'Tags (comma separated)'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<ReadingStatus>(
                  initialValue: status,
                  decoration: const InputDecoration(labelText: 'Status'),
                  items: ReadingStatus.values
                      .map((s) => DropdownMenuItem(value: s, child: Text(s.name)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setDialogState(() => status = v);
                  },
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Right-to-Left (RTL)'),
                  value: rtl,
                  onChanged: (v) => setDialogState(() => rtl = v),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                widget.controller.updateNovel(
                  novel.copyWith(
                    title: titleCtrl.text.trim().isEmpty
                        ? novel.title
                        : titleCtrl.text.trim(),
                    author: authorCtrl.text.trim().isEmpty
                        ? novel.author
                        : authorCtrl.text.trim(),
                    synopsis: synCtrl.text.trim(),
                    tags: tagsCtrl.text
                        .split(',')
                        .map((e) => e.trim())
                        .where((e) => e.isNotEmpty)
                        .toList(),
                    status: status,
                    rtl: rtl,
                  ),
                );
                Navigator.pop(ctx);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  void _showTermReplacementSheet(Novel novel) {
    final patCtrl = TextEditingController();
    final repCtrl = TextEditingController();
    final bulkCtrl = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final rules = widget.controller.termsForNovel(novel.id);
          return Padding(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 20,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Term replacement',
                          style: TextStyle(
                            fontFamily: 'serif',
                            fontSize: 21,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      TextButton.icon(
                        onPressed: () {
                          final exported = widget.controller.exportTermsTxt(novel.id);
                          Clipboard.setData(ClipboardData(text: exported));
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Copied .txt rules to clipboard.')),
                          );
                        },
                        icon: const Icon(Icons.copy, size: 16),
                        label: const Text('Export'),
                      ),
                    ],
                  ),
                  const Text(
                    'Applied to both reading display and TTS pronunciation.',
                    style: TextStyle(fontSize: 12.5),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: patCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Find',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: repCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Replace with',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.add_circle),
                        onPressed: () {
                          if (patCtrl.text.trim().isEmpty) return;
                          widget.controller.addTermRule(
                            TermRule(
                              id: 'term-${DateTime.now().microsecondsSinceEpoch}',
                              novelId: novel.id,
                              pattern: patCtrl.text.trim(),
                              replacement: repCtrl.text.trim(),
                              enabled: true,
                            ),
                          );
                          patCtrl.clear();
                          repCtrl.clear();
                          setSheetState(() {});
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  for (final r in rules)
                    SwitchListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      value: r.enabled,
                      onChanged: (v) {
                        widget.controller.updateTermRule(r.copyWith(enabled: v));
                        setSheetState(() {});
                      },
                      title: Text('${r.pattern}  →  ${r.replacement}'),
                      secondary: IconButton(
                        icon: const Icon(Icons.delete_outline, size: 18),
                        onPressed: () {
                          widget.controller.deleteTermRule(r.id);
                          setSheetState(() {});
                        },
                      ),
                    ),
                  const Divider(height: 24),
                  const Text(
                    'Import .txt list (one word=replacement per line)',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: bulkCtrl,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      hintText: 'oldName=NewName\nQi=Spirit Energy',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Align(
                    alignment: Alignment.centerRight,
                    child: OutlinedButton(
                      onPressed: () {
                        final count = widget.controller
                            .importTermsTxt(novel.id, bulkCtrl.text);
                        bulkCtrl.clear();
                        setSheetState(() {});
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Imported $count replacement rules.')),
                        );
                      },
                      child: const Text('Import lines'),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _showStorySoFarSheet(Novel novel) {
    final askCtrl = TextEditingController();
    var answers = <({int chapterIndex, String chapterTitle, String snippet})>[];
    final recap = widget.controller.recapService.buildRecap(novel);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final palette = ReaderThemePalette.resolve(
            widget.controller.settings,
            systemBrightness: MediaQuery.platformBrightnessOf(ctx),
          );
          return SizedBox(
            height: MediaQuery.of(ctx).size.height * 0.78,
            child: Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 20,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
              ),
              child: ListView(
                children: [
                  const Text(
                    'Story so far',
                    style: TextStyle(
                      fontFamily: 'serif',
                      fontSize: 24,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: palette.surfaceElevated,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: palette.accent.withValues(alpha: 0.4)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.auto_awesome, color: palette.accent, size: 18),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            recap.welcomeBackLine,
                            style: const TextStyle(fontSize: 13.5, height: 1.4),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Ask (spoiler-free)',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: askCtrl,
                          decoration: const InputDecoration(
                            hintText: 'Ask about people, items, or clues read so far...',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: () {
                          setSheetState(() {
                            answers = widget.controller.recapService
                                .answerQuestion(novel, askCtrl.text);
                          });
                        },
                        child: const Text('Ask'),
                      ),
                    ],
                  ),
                  for (final hit in answers)
                    Card(
                      margin: const EdgeInsets.only(top: 8),
                      child: ListTile(
                        title: Text(hit.chapterTitle, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                        subtitle: Text(hit.snippet),
                      ),
                    ),
                  const SizedBox(height: 18),
                  const Text(
                    'People & places',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                  ),
                  const SizedBox(height: 6),
                  for (final e in recap.entities)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: CircleAvatar(
                        radius: 15,
                        backgroundColor: palette.accent.withValues(alpha: 0.2),
                        child: Text(e.name.characters.first),
                      ),
                      title: Text(e.name),
                      subtitle: Text(
                        [
                          '${e.mentions} mentions',
                          'from Ch. ${e.firstChapterIndex + 1}',
                          if (e.gender != null) e.gender!.name,
                          if (e.note != null && e.note!.isNotEmpty) e.note!,
                        ].join(' · '),
                      ),
                    ),
                  const SizedBox(height: 14),
                  const Text(
                    'Chapter recap',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                  ),
                  const SizedBox(height: 6),
                  for (final s in recap.chapterSummaries)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Text(s, style: const TextStyle(fontSize: 13, height: 1.45)),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _showCharactersSheet(Novel novel) {
    final nameCtrl = TextEditingController();
    final aliasCtrl = TextEditingController();
    final noteCtrl = TextEditingController();
    var gender = CharacterGender.unknown;
    String? voiceId;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final fresh = widget.controller.novelById(novel.id) ?? novel;
          return Padding(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 20,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Characters & voices',
                    style: TextStyle(fontFamily: 'serif', fontSize: 22, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 8),
                  for (final ch in fresh.characters)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text('${ch.name} (${ch.gender.name})'),
                      subtitle: Text([
                        if (ch.aliases.isNotEmpty) 'Aliases: ${ch.aliases.join(", ")}',
                        if (ch.notes.isNotEmpty) ch.notes,
                        if (ch.voiceId != null)
                          'Voice: ${VoiceCatalog.byId(ch.voiceId!).name}',
                      ].join('\n')),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline),
                        onPressed: () {
                          widget.controller.deleteCharacter(fresh.id, ch.id);
                          setSheetState(() {});
                        },
                      ),
                    ),
                  const Divider(),
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(labelText: 'Character name'),
                  ),
                  TextField(
                    controller: aliasCtrl,
                    decoration: const InputDecoration(labelText: 'Aliases (comma separated)'),
                  ),
                  TextField(
                    controller: noteCtrl,
                    decoration: const InputDecoration(labelText: 'Private note'),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<CharacterGender>(
                          initialValue: gender,
                          decoration: const InputDecoration(labelText: 'Pronoun / gender'),
                          items: CharacterGender.values
                              .map((g) => DropdownMenuItem(value: g, child: Text(g.name)))
                              .toList(),
                          onChanged: (v) {
                            if (v != null) setSheetState(() => gender = v);
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: DropdownButtonFormField<String?>(
                          initialValue: voiceId,
                          decoration: const InputDecoration(labelText: 'Voice'),
                          items: [
                            const DropdownMenuItem(value: null, child: Text('Default')),
                            ...VoiceCatalog.voices.map(
                              (v) => DropdownMenuItem(value: v.id, child: Text(v.name)),
                            ),
                          ],
                          onChanged: (v) => setSheetState(() => voiceId = v),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton(
                      onPressed: () {
                        if (nameCtrl.text.trim().isEmpty) return;
                        widget.controller.upsertCharacter(
                          fresh.id,
                          CharacterNote(
                            id: 'char-${DateTime.now().microsecondsSinceEpoch}',
                            name: nameCtrl.text.trim(),
                            aliases: aliasCtrl.text
                                .split(',')
                                .map((e) => e.trim())
                                .where((e) => e.isNotEmpty)
                                .toList(),
                            gender: gender,
                            notes: noteCtrl.text.trim(),
                            voiceId: voiceId,
                          ),
                        );
                        nameCtrl.clear();
                        aliasCtrl.clear();
                        noteCtrl.clear();
                        setSheetState(() {});
                      },
                      child: const Text('Add character'),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _showGlossarySheet(Novel novel) {
    final srcCtrl = TextEditingController();
    final dstCtrl = TextEditingController();
    final selected = <String>{};

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final entries = widget.controller.glossaryForNovel(novel.id);
          return Padding(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 20,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Translation glossary',
                          style: TextStyle(fontFamily: 'serif', fontSize: 21, fontWeight: FontWeight.w600),
                        ),
                      ),
                      if (selected.isNotEmpty)
                        TextButton.icon(
                          onPressed: () {
                            widget.controller.deleteGlossaryEntries(selected);
                            selected.clear();
                            setSheetState(() {});
                          },
                          icon: const Icon(Icons.delete_outline, size: 18),
                          label: Text('Delete (${selected.length})'),
                        ),
                    ],
                  ),
                  SwitchListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Manual glossary edits only'),
                    subtitle: const Text('Prevents automatic translation bloat'),
                    value: widget.controller.settings.manualGlossaryOnly,
                    onChanged: (v) {
                      widget.controller.updateSettings(
                        widget.controller.settings.copyWith(manualGlossaryOnly: v),
                      );
                      setSheetState(() {});
                    },
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: srcCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Source term',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: dstCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Target term',
                            isDense: true,
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.add_circle),
                        onPressed: () {
                          if (srcCtrl.text.trim().isEmpty || dstCtrl.text.trim().isEmpty) {
                            return;
                          }
                          widget.controller.addGlossaryEntry(
                            GlossaryEntry(
                              id: 'gl-${DateTime.now().microsecondsSinceEpoch}',
                              novelId: novel.id,
                              sourceTerm: srcCtrl.text.trim(),
                              targetTerm: dstCtrl.text.trim(),
                              isManual: true,
                            ),
                          );
                          srcCtrl.clear();
                          dstCtrl.clear();
                          setSheetState(() {});
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  for (final g in entries)
                    CheckboxListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      value: selected.contains(g.id),
                      onChanged: (checked) {
                        setSheetState(() {
                          if (checked == true) {
                            selected.add(g.id);
                          } else {
                            selected.remove(g.id);
                          }
                        });
                      },
                      title: Text('${g.sourceTerm}  →  ${g.targetTerm}'),
                      subtitle: Text(g.locked ? 'Locked' : (g.ignored ? 'Ignored' : g.category)),
                      secondary: IconButton(
                        tooltip: g.locked ? 'Unlock' : 'Lock term',
                        icon: Icon(g.locked ? Icons.lock : Icons.lock_open, size: 18),
                        onPressed: () {
                          widget.controller.updateGlossaryEntry(
                            g.copyWith(locked: !g.locked),
                          );
                          setSheetState(() {});
                        },
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final novel = widget.controller.novelById(widget.novelId);
        if (novel == null) {
          return Scaffold(
            appBar: AppBar(),
            body: const Center(child: Text('Novel not found.')),
          );
        }
        final palette = ReaderThemePalette.resolve(
          widget.controller.settings,
          systemBrightness: MediaQuery.platformBrightnessOf(context),
        );

        final ordered = _reverseChapters
            ? novel.chapters.reversed.toList()
            : novel.chapters;
        final groupCount = (ordered.length / 100).ceil().clamp(1, 999);
        final safeGroup = _groupIndex.clamp(0, groupCount - 1);
        final start = safeGroup * 100;
        final end = (start + 100).clamp(0, ordered.length);
        final slice = ordered.sublist(start, end);

        return Scaffold(
          appBar: AppBar(
            actions: [
              IconButton(
                tooltip: 'Check updates',
                icon: _checkingUpdates
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.refresh),
                onPressed: _checkingUpdates ? null : () => _handleRefresh(novel),
              ),
              PopupMenuButton<String>(
                onSelected: (v) async {
                  switch (v) {
                    case 'edit':
                      _editMetadata(novel);
                    case 'open_source':
                      final url = novel.sourceUrl?.trim();
                      if (url != null && url.isNotEmpty) {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => InAppBrowserScreen(
                              controller: widget.controller,
                              initialUrl: url,
                              sourceName: novel.sourceName,
                            ),
                          ),
                        );
                      }
                    case 'translate_title':
                      await widget.controller.translateNovelTitle(novel.id);
                    case 'toggle_title':
                      widget.controller.updateNovel(
                        novel.copyWith(showTranslatedTitle: !novel.showTranslatedTitle),
                      );
                    case 'remove_trans_title':
                      widget.controller.removeTranslatedTitle(novel.id);
                    case 'mark_all_read':
                      final updatedChapters = novel.chapters
                          .map((c) => c.copyWith(isRead: true))
                          .toList();
                      widget.controller.updateNovel(
                        novel.copyWith(
                          chapters: updatedChapters,
                          status: ReadingStatus.completed,
                        ),
                      );
                    case 'export_md':
                      final md = widget.controller.exportNotebookMarkdown(novel.id);
                      await Clipboard.setData(ClipboardData(text: md));
                      if (!context.mounted) return;
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Notebook exported as Markdown to clipboard.')),
                      );
                    case 'delete':
                      widget.controller.removeNovel(novel.id);
                      Navigator.pop(context);
                  }
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(value: 'edit', child: Text('Edit details')),
                  if (novel.sourceUrl != null && novel.sourceUrl!.trim().isNotEmpty)
                    PopupMenuItem(
                      value: 'open_source',
                      child: Text(
                        'Open source page${novel.sourceName != null ? ' (${novel.sourceName})' : ''}',
                      ),
                    ),
                  const PopupMenuItem(
                    value: 'translate_title',
                    child: Text('Translate title & synopsis'),
                  ),
                  if (novel.translatedTitle != null)
                    PopupMenuItem(
                      value: 'toggle_title',
                      child: Text(novel.showTranslatedTitle
                          ? 'Show original title'
                          : 'Show translated title'),
                    ),
                  if (novel.translatedTitle != null)
                    const PopupMenuItem(
                      value: 'remove_trans_title',
                      child: Text('Remove translated title'),
                    ),
                  const PopupMenuItem(
                    value: 'mark_all_read',
                    child: Text('Mark all read'),
                  ),
                  const PopupMenuItem(
                    value: 'export_md',
                    child: Text('Export Notebook (.md)'),
                  ),
                  const PopupMenuDivider(),
                  const PopupMenuItem(value: 'delete', child: Text('Remove from shelf')),
                ],
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 40),
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  GestureDetector(
                    onTap: () => _openFullCover(novel),
                    child: BookCover(novel: novel, width: 112, height: 162),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          novel.displayTitle,
                          textDirection:
                              novel.rtl ? TextDirection.rtl : TextDirection.ltr,
                          style: const TextStyle(
                            fontFamily: 'serif',
                            fontSize: 23,
                            fontWeight: FontWeight.w600,
                            height: 1.15,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          novel.author,
                          style: TextStyle(color: palette.mutedText, fontSize: 14),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            Chip(
                              label: Text(switch (novel.status) {
                                ReadingStatus.planToRead => 'Plan to Read',
                                ReadingStatus.reading => 'Reading',
                                ReadingStatus.completed => 'Completed',
                                ReadingStatus.paused => 'Paused',
                                ReadingStatus.marinating => 'Marinating',
                                ReadingStatus.dropped => 'Dropped',
                              }),
                              visualDensity: VisualDensity.compact,
                            ),
                            for (final tag in novel.tags.take(3))
                              Chip(
                                label: Text(tag),
                                visualDensity: VisualDensity.compact,
                              ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '${novel.chapters.length} chapter${novel.chapters.length == 1 ? '' : 's'}'
                          '${novel.chapters.any((c) => !c.isDownloaded) ? ' · ${novel.chapters.where((c) => c.isDownloaded && c.paragraphs.isNotEmpty).length} saved' : ' · ${novel.totalWords} words'}',
                          style: TextStyle(color: palette.mutedText, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: () => _openReader(),
                      icon: const Icon(Icons.menu_book),
                      label: Text(
                        novel.progress > 0 ? 'Continue Ch. ${novel.lastChapterIndex + 1}' : 'Start reading',
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: () {
                      widget.controller.startTts(
                        novelId: novel.id,
                        chapterIndex: novel.lastChapterIndex,
                        paragraphIndex: novel.lastParagraphIndex,
                      );
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => ListeningScreen(controller: widget.controller),
                        ),
                      );
                    },
                    icon: const Icon(Icons.headphones),
                    label: const Text('Listen'),
                  ),
                  if (novel.chapters.any((c) {
                    final u = c.sourceUrl ?? '';
                    return (u.startsWith('http://') || u.startsWith('https://')) &&
                        (!c.isDownloaded || c.paragraphs.isEmpty);
                  })) ...[
                    const SizedBox(width: 8),
                    IconButton.outlined(
                      tooltip: _downloading
                          ? 'Downloading $_downloadDone/$_downloadTotal'
                          : 'Download next 25 chapters',
                      onPressed: _downloading
                          ? null
                          : () => _handleDownloadPending(novel),
                      icon: _downloading
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.cloud_download_outlined, size: 20),
                    ),
                  ],
                ],
              ),
              if (_downloading) ...[
                const SizedBox(height: 8),
                LinearProgressIndicator(
                  value: _downloadTotal > 0 ? _downloadDone / _downloadTotal : null,
                ),
                const SizedBox(height: 4),
                Text(
                  'Downloading chapters $_downloadDone / $_downloadTotal...',
                  style: TextStyle(color: palette.mutedText, fontSize: 11.5),
                ),
              ],
              const SizedBox(height: 14),
              Text(
                novel.displaySynopsis,
                textDirection: novel.rtl ? TextDirection.rtl : TextDirection.ltr,
                style: TextStyle(color: palette.mutedText, height: 1.5),
              ),
              const SizedBox(height: 16),
              // Tool actions row
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    ActionChip(
                      avatar: const Icon(Icons.auto_awesome, size: 16),
                      label: const Text('Story so far'),
                      onPressed: () => _showStorySoFarSheet(novel),
                    ),
                    const SizedBox(width: 8),
                    ActionChip(
                      avatar: const Icon(Icons.find_replace, size: 16),
                      label: const Text('Terms'),
                      onPressed: () => _showTermReplacementSheet(novel),
                    ),
                    const SizedBox(width: 8),
                    ActionChip(
                      avatar: const Icon(Icons.people_outline, size: 16),
                      label: const Text('Characters'),
                      onPressed: () => _showCharactersSheet(novel),
                    ),
                    const SizedBox(width: 8),
                    ActionChip(
                      avatar: const Icon(Icons.translate, size: 16),
                      label: const Text('Glossary'),
                      onPressed: () => _showGlossarySheet(novel),
                    ),
                  ],
                ),
              ),
              const Divider(height: 28),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Contents',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontFamily: 'serif', fontSize: 20, fontWeight: FontWeight.w600),
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () =>
                        setState(() => _reverseChapters = !_reverseChapters),
                    icon: Icon(
                      _reverseChapters ? Icons.arrow_upward : Icons.arrow_downward,
                      size: 16,
                    ),
                    label: Text(_reverseChapters ? 'Newest' : 'Oldest'),
                  ),
                ],
              ),
              if (groupCount > 1)
                Wrap(
                  spacing: 6,
                  children: [
                    for (var g = 0; g < groupCount; g++)
                      ChoiceChip(
                        label: Text('${g * 100 + 1}-${((g + 1) * 100).clamp(0, ordered.length)}'),
                        selected: safeGroup == g,
                        onSelected: (_) => setState(() => _groupIndex = g),
                      ),
                  ],
                ),
              const SizedBox(height: 6),
              for (final ch in slice)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: IconButton(
                    tooltip: ch.isRead ? 'Mark unread' : 'Mark read',
                    icon: Icon(
                      ch.isRead ? Icons.check_circle : Icons.radio_button_unchecked,
                      color: ch.isRead ? palette.accent : palette.mutedText,
                    ),
                    onPressed: () =>
                        widget.controller.setChapterRead(novel.id, ch.index, !ch.isRead),
                  ),
                  title: Text(
                    ch.translatedTitle ?? ch.title,
                    textDirection: novel.rtl ? TextDirection.rtl : TextDirection.ltr,
                    style: TextStyle(
                      color: ch.isRead ? palette.mutedText : palette.text,
                      fontWeight: ch.index == novel.lastChapterIndex
                          ? FontWeight.w600
                          : FontWeight.normal,
                    ),
                  ),
                  subtitle: Text(
                    ch.isDownloaded && ch.paragraphs.isNotEmpty
                        ? '${ch.wordCount} words · ~${ch.estimatedMinutes()} min'
                        : 'Online · tap to fetch',
                  ),
                  trailing: Icon(
                    ch.isDownloaded && ch.paragraphs.isNotEmpty
                        ? Icons.chevron_right
                        : Icons.cloud_download_outlined,
                    size: ch.isDownloaded && ch.paragraphs.isNotEmpty ? 22 : 18,
                    color: ch.isDownloaded && ch.paragraphs.isNotEmpty
                        ? palette.mutedText
                        : palette.accent,
                  ),
                  onTap: () => _openReader(chapterIndex: ch.index),
                ),
            ],
          ),
        );
      },
    );
  }
}
