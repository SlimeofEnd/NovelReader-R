import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:novel_reader_r/main.dart';
import 'package:novel_reader_r/services/storage_service.dart';
import 'package:novel_reader_r/state/app_controller.dart';

Future<AppController> _createTestController() async {
  final controller = AppController(
    storage: StorageService(backend: InMemoryStorageBackend()),
  );
  await controller.init();
  return controller;
}

void main() {
  testWidgets('Reference-aligned flow: Library, Discover, Reader, Stats, Progress, Settings',
      (tester) async {
    // Test on mobile portrait aspect ratio matching reference screenshots.
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final controller = await _createTestController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(NovelReaderApp(controller: controller));
    await tester.pumpAndSettle();

    // Fresh install starts with empty Library ("Bring your own books")
    expect(find.textContaining('own books', findRichText: true), findsOneWidget);
    expect(find.text('Add a book'), findsOneWidget);
    expect(find.text('Browse free libraries'), findsOneWidget);
    expect(find.text('PICKING UP WHERE YOU LEFT OFF'), findsNothing);

    // Discover tab (2nd tab in dock — tap Semantics label "Discover")
    await tester.tap(find.bySemanticsLabel('Discover'));
    await tester.pumpAndSettle();
    expect(find.text('Discover'), findsWidgets);
    expect(find.text('Plugins'), findsOneWidget);
    expect(find.text('Top picks'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Royal Road'),
      120,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Royal Road'), findsOneWidget);

    // Tap Offline Demo Feed -> opens InAppBrowserScreen -> select book -> Add Novel sheet -> Library
    await tester.scrollUntilVisible(
      find.text('Offline Demo Feed'),
      -120,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Offline Demo Feed'));
    await tester.pumpAndSettle();
    expect(find.text('Featured Fiction'), findsOneWidget);
    await tester.tap(find.text('The Clockwork Meridian').last);
    await tester.pumpAndSettle();
    expect(find.text('SYNOPSIS'), findsOneWidget);
    await tester.tap(find.text('Add to Library'));
    await tester.pumpAndSettle();
    expect(find.text('Add Novel'), findsOneWidget);
    await tester.tap(find.text('Add to Library').last);
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Added "The Clockwork Meridian" (3 ch) to Library'),
      findsOneWidget,
    );
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    // Back to Library -> newly added novel now appears on shelf
    await tester.tap(find.bySemanticsLabel('Library'));
    await tester.pumpAndSettle();
    expect(find.text('Continue '), findsOneWidget);
    expect(find.text('reading'), findsOneWidget);
    expect(find.text('PICKING UP WHERE YOU LEFT OFF'), findsOneWidget);
    expect(find.text('YOUR SHELF'), findsOneWidget);
    expect(find.text('The Clockwork Meridian'), findsWidgets);

    // Filter to Web novels via the compact expandable scope switcher pill
    expect(find.byTooltip('Shelf scope: All (tap to expand)'), findsOneWidget);
    expect(find.byTooltip('Web novels'), findsNothing);
    await tester.tap(find.byTooltip('Shelf scope: All (tap to expand)'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Web novels'));
    await tester.pumpAndSettle();
    expect(
      find.byTooltip('Shelf scope: Web novels (tap to expand)'),
      findsOneWidget,
    );
    expect(find.text('The Clockwork Meridian'), findsWidgets);

    // Tap hero card -> opens ReaderScreen directly for the newly imported novel
    await tester.tap(find.text('The Clockwork Meridian').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('The Brass Compass'), findsWidgets);
    expect(
      find.textContaining('Rain traced silver seams', findRichText: true),
      findsOneWidget,
    );

    // Toggle reader chrome (new 5-item bottom bar + Display 3-tab sheet + Translate sheet) and return to HomeShell
    await tester.tap(find.textContaining('Three delicate rings'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.text('Bookmark'), findsOneWidget);
    expect(find.text('Notes'), findsOneWidget);
    expect(find.text('Listen'), findsOneWidget);
    expect(find.text('Chapters'), findsOneWidget);
    expect(find.text('Display'), findsOneWidget);
    expect(find.text('Auto-turn'), findsOneWidget);

    await tester.tap(find.text('Display'));
    await tester.pumpAndSettle();
    expect(find.text('Text'), findsOneWidget);
    expect(find.text('Look'), findsOneWidget);
    expect(find.text('Reading'), findsOneWidget);
    await tester.tap(find.text('Look'));
    await tester.pumpAndSettle();
    expect(find.text('Void'), findsOneWidget);
    expect(find.text('Parchment'), findsOneWidget);
    await tester.tap(find.text('Reading'));
    await tester.pumpAndSettle();
    expect(find.text('Page effect'), findsOneWidget);
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Translate this chapter'));
    await tester.pumpAndSettle();
    expect(find.text('Translate this chapter'), findsWidgets);
    expect(find.text('Summarize'), findsOneWidget);
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();

    // Stats tab
    await tester.tap(find.bySemanticsLabel('Stats'));
    await tester.pumpAndSettle();
    expect(find.text('Reading stats'), findsOneWidget);
    expect(find.text('Custom'), findsOneWidget);

    // Open dedicated Reading progress / Achievements screen (55 badges) & Rank style picker
    await tester.tap(find.text('Novice').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('/ 55)'), findsOneWidget);
    await tester.tap(find.byTooltip('Rank theme style'));
    await tester.pumpAndSettle();
    expect(find.text('Your reading so far'), findsOneWidget);
    expect(find.text('CULTIVATION'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Back'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Scroll Stats down to verify YOUR RHYTHM section and floating dock folding
    await tester.drag(find.text('Reading stats'), const Offset(0, -500));
    await tester.pumpAndSettle();
    expect(find.text('YOUR RHYTHM'), findsOneWidget);
    expect(find.bySemanticsLabel('Expand navigation dock'), findsOneWidget);

    // Re-expand dock and open Settings tab (clean grouped list) + dedicated sub-screens
    await tester.tap(find.bySemanticsLabel('Expand navigation dock'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Offline & Ad-Free'), findsOneWidget);

    Future<void> openAndBack(String rowLabel, String expectedText) async {
      await tester.scrollUntilVisible(
        find.text(rowLabel).first,
        180,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(rowLabel).first);
      await tester.pumpAndSettle();
      expect(find.text(expectedText), findsWidgets);
      await tester.tap(find.bySemanticsLabel('Back'));
      await tester.pumpAndSettle();
    }

    await openAndBack('Reader preferences', 'THEME');
    await openAndBack('Listening settings', 'VOICE SOURCE');
    await openAndBack('Background sound', 'AMBIENT SOUNDS');
    await openAndBack('AI features', 'Local Offline Mode');
    // Vocabulary + Text size slider bottom sheet
    await tester.scrollUntilVisible(
      find.text('Vocabulary').first,
      180,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Vocabulary').first);
    await tester.pumpAndSettle();
    expect(find.text('Vocabulary'), findsWidgets);
    await tester.tap(find.byTooltip('Text size'));
    await tester.pumpAndSettle();
    expect(find.text('Text size'), findsOneWidget);
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Back'));
    await tester.pumpAndSettle();

    await openAndBack('Download settings', 'Download ahead');
    await openAndBack('Update status', 'NEEDS MANUAL CHECKING');
    await openAndBack('Storage', 'Image cache');
    await openAndBack('Reading history', 'Removed');
    await openAndBack('Appearance', 'AMOLED black');
    await openAndBack('Tab bar', 'TABS ON THE BAR');
    await openAndBack('Notifications', 'CHANNELS');
    await openAndBack('FAQ', 'Show tutorial again');

    await tester.scrollUntilVisible(
      find.text('Backup & restore'),
      -180,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Backup & restore'), findsOneWidget);

    // Jump back to Library, verify Sort & Filter bottom sheet, and floating 3-step Add popup
    await tester.tap(find.bySemanticsLabel('Library'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Sort and filter shelf'));
    await tester.pumpAndSettle();
    expect(find.text('SORT LIBRARY'), findsOneWidget);
    await tester.tapAt(const Offset(20, 20));
    await tester.pumpAndSettle();

    await tester.tap(find.bySemanticsLabel('Import web novel or book'));
    await tester.pumpAndSettle();
    expect(find.text('What are you adding?'), findsOneWidget);
    await tester.tap(find.text('Book or file'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Add a book', findRichText: true),
      findsOneWidget,
    );
    expect(find.text('Pick a file'), findsOneWidget);
  });
}
