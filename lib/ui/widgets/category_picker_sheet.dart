import 'package:flutter/material.dart';

import '../../state/app_controller.dart';
import '../../theme/app_theme.dart';

/// Shared multi-select "Add to category" bottom sheet matching the reference
/// screenshot (`photo-20270102-114035-h4ebrc.jpg`): dark rounded modal, drag
/// handle, serif title + gold "Done", warm accent dot per category, and right
/// square checkboxes (gold filled with dark checkmark when selected).
Future<void> showAddToCategorySheet({
  required BuildContext context,
  required AppController controller,
  required Iterable<String> novelIds,
  required ReaderThemePalette palette,
  List<String>? initialSelectedCategoryIds,
  VoidCallback? onSaved,
}) async {
  final targetIds = novelIds.toList();
  if (targetIds.isEmpty) return;

  final initial = <String>{
    if (initialSelectedCategoryIds != null)
      ...initialSelectedCategoryIds
    else if (targetIds.length == 1)
      ...(controller.novelById(targetIds.first)?.effectiveCategoryIds ??
          const []),
  };
  final selected = Set<String>.from(initial);

  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: palette.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
    ),
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setSheetState) {
        final cats = controller.categories;
        final darkOnAccent = palette.accent.computeLuminance() > 0.35
            ? const Color(0xFF1A1510)
            : Colors.white;
        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(ctx).size.height * 0.72,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox(height: 10),
                Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: palette.mutedText.withValues(alpha: 0.42),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 16, 14, 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Add to category',
                          style: TextStyle(
                            fontFamily: 'serif',
                            fontSize: 22,
                            fontWeight: FontWeight.w500,
                            color: palette.text,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          controller.updateNovelCategories(
                            targetIds,
                            selected.toList(),
                          );
                          onSaved?.call();
                          Navigator.pop(ctx);
                        },
                        child: Text(
                          'Done',
                          style: TextStyle(
                            color: palette.accent,
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Flexible(
                  child: cats.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.fromLTRB(22, 12, 22, 20),
                          child: Text(
                            'No categories yet. Create one below.',
                            style: TextStyle(
                              color: palette.mutedText,
                              fontSize: 14,
                            ),
                          ),
                        )
                      : ListView.builder(
                          shrinkWrap: true,
                          padding: const EdgeInsets.fromLTRB(14, 2, 14, 8),
                          itemCount: cats.length,
                          itemBuilder: (_, i) {
                            final cat = cats[i];
                            final checked = selected.contains(cat.id);
                            return InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: () => setSheetState(() {
                                if (checked) {
                                  selected.remove(cat.id);
                                } else {
                                  selected.add(cat.id);
                                }
                              }),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 14,
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 10,
                                      height: 10,
                                      decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: palette.accent,
                                      ),
                                    ),
                                    const SizedBox(width: 18),
                                    Expanded(
                                      child: Text(
                                        cat.name,
                                        style: TextStyle(
                                          color: palette.text,
                                          fontSize: 15.5,
                                          fontWeight: FontWeight.w400,
                                        ),
                                      ),
                                    ),
                                    AnimatedContainer(
                                      duration:
                                          const Duration(milliseconds: 140),
                                      width: 22,
                                      height: 22,
                                      decoration: BoxDecoration(
                                        color: checked
                                            ? palette.accent
                                            : Colors.transparent,
                                        borderRadius: BorderRadius.circular(4),
                                        border: Border.all(
                                          color: checked
                                              ? palette.accent
                                              : palette.mutedText
                                                  .withValues(alpha: 0.7),
                                          width: 1.8,
                                        ),
                                      ),
                                      child: checked
                                          ? Icon(
                                              Icons.check_rounded,
                                              size: 16,
                                              color: darkOnAccent,
                                            )
                                          : null,
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 2, 20, 14),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: () async {
                        final nameCtrl = TextEditingController();
                        final created = await showDialog<String>(
                          context: ctx,
                          builder: (dCtx) => AlertDialog(
                            title: const Text('New category'),
                            content: TextField(
                              controller: nameCtrl,
                              autofocus: true,
                              decoration: const InputDecoration(
                                hintText: 'e.g. AO3, Cultivation, Favorites',
                              ),
                              onSubmitted: (v) =>
                                  Navigator.pop(dCtx, v.trim()),
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(dCtx),
                                child: const Text('Cancel'),
                              ),
                              FilledButton(
                                onPressed: () =>
                                    Navigator.pop(dCtx, nameCtrl.text.trim()),
                                child: const Text('Create'),
                              ),
                            ],
                          ),
                        );
                        nameCtrl.dispose();
                        if (created != null && created.isNotEmpty) {
                          final before =
                              controller.categories.map((c) => c.id).toSet();
                          controller.addCategory(created);
                          final added = controller.categories
                              .where((c) => !before.contains(c.id))
                              .firstOrNull;
                          if (added != null) {
                            setSheetState(() => selected.add(added.id));
                          }
                        }
                      },
                      icon: Icon(
                        Icons.add_rounded,
                        color: palette.accent,
                        size: 18,
                      ),
                      label: Text(
                        'New category',
                        style: TextStyle(color: palette.accent),
                      ),
                    ),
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
