import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../state/app_controller.dart';
import '../../theme/app_theme.dart';
import '../screens/reader_screen.dart';

/// Shared Add / Import bottom sheet launched from the floating + FAB
/// on Library, Discover, or individual source cards.
void showAddImportSheet(
  BuildContext context,
  AppController controller, {
  String initialUrl = '',
  String? sourceHint,
}) {
  final urlCtrl = TextEditingController(text: initialUrl);
  final txtTitleCtrl = TextEditingController();
  final txtBodyCtrl = TextEditingController();
  String? errorMsg;
  var busy = false;
  final outerMessenger = ScaffoldMessenger.of(context);
  final outerNav = Navigator.of(context);

  void maybeOpen(String novelId) {
    if (!controller.settings.openBookAfterImport) return;
    outerNav.push(
      MaterialPageRoute(
        builder: (_) => ReaderScreen(controller: controller, novelId: novelId),
      ),
    );
  }

  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheetState) {
        final palette = ReaderThemePalette.resolve(
          controller.settings,
          systemBrightness: MediaQuery.platformBrightnessOf(ctx),
        );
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
                Text(
                  sourceHint != null ? 'Add from $sourceHint' : 'Add to your shelf',
                  style: const TextStyle(
                    fontFamily: 'serif',
                    fontSize: 22,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Paste a public web novel link, try demo://signal-horizon offline, or import local EPUB/TXT files.',
                  style: TextStyle(color: palette.mutedText, fontSize: 13),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: urlCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Web Novel URL',
                    hintText: 'demo://starlight-express or https://...',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.link),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: busy
                            ? null
                            : () async {
                                final input = urlCtrl.text.trim().isEmpty
                                    ? 'demo://signal-horizon'
                                    : urlCtrl.text.trim();
                                setSheetState(() {
                                  busy = true;
                                  errorMsg = null;
                                });
                                try {
                                  final res =
                                      await controller.importWebNovelUrl(input);
                                  if (!ctx.mounted) return;
                                  Navigator.pop(ctx);
                                  outerMessenger.showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        'Added "${res.novel.title}" (${res.novel.chapters.length} chapters).',
                                      ),
                                    ),
                                  );
                                  maybeOpen(res.novel.id);
                                } catch (e) {
                                  setSheetState(() {
                                    busy = false;
                                    errorMsg = e.toString();
                                  });
                                }
                              },
                        icon: busy
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.download),
                        label: const Text('Fetch URL'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    OutlinedButton.icon(
                      onPressed: busy
                          ? null
                          : () async {
                              try {
                                final file = await FilePicker.pickFile(
                                  type: FileType.custom,
                                  allowedExtensions: const ['epub', 'txt'],
                                );
                                if (file == null) return;
                                final bytes = await file.xFile.readAsBytes();
                                final name = file.name;
                                if (name.toLowerCase().endsWith('.epub')) {
                                  final imported = controller.importEpubBytes(
                                    bytes,
                                    fallbackTitle: name,
                                  );
                                  if (!ctx.mounted) return;
                                  Navigator.pop(ctx);
                                  outerMessenger.showSnackBar(
                                    SnackBar(
                                      content:
                                          Text('Imported EPUB "${imported.title}".'),
                                    ),
                                  );
                                  maybeOpen(imported.id);
                                } else {
                                  final text = String.fromCharCodes(bytes);
                                  final imported = controller.importTxtContent(
                                    text,
                                    title: name.replaceAll(
                                      RegExp(r'\.txt$', caseSensitive: false),
                                      '',
                                    ),
                                  );
                                  if (!ctx.mounted) return;
                                  Navigator.pop(ctx);
                                  outerMessenger.showSnackBar(
                                    SnackBar(
                                      content:
                                          Text('Imported TXT "${imported.title}".'),
                                    ),
                                  );
                                  maybeOpen(imported.id);
                                }
                              } catch (e) {
                                setSheetState(
                                    () => errorMsg = 'File import failed: $e');
                              }
                            },
                      icon: const Icon(Icons.upload_file),
                      label: const Text('EPUB / TXT'),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                const Divider(),
                const SizedBox(height: 10),
                const Text(
                  'Quick Paste TXT Story',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: txtTitleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Book title',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: txtBodyCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Text content (splits on "Chapter N" headings)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton.icon(
                    onPressed: () {
                      final raw = txtBodyCtrl.text.trim();
                      if (raw.isEmpty) return;
                      final imported = controller.importTxtContent(
                        raw,
                        title: txtTitleCtrl.text.trim().isEmpty
                            ? 'Pasted Story'
                            : txtTitleCtrl.text.trim(),
                      );
                      Navigator.pop(ctx);
                      outerMessenger.showSnackBar(
                        SnackBar(
                          content: Text(
                            'Added "${imported.title}" (${imported.chapters.length} chapters).',
                          ),
                        ),
                      );
                      maybeOpen(imported.id);
                    },
                    icon: const Icon(Icons.note_add_outlined),
                    label: const Text('Save TXT Book'),
                  ),
                ),
                if (errorMsg != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    errorMsg!,
                    style: const TextStyle(color: Colors.redAccent, fontSize: 12),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    ),
  );
}
