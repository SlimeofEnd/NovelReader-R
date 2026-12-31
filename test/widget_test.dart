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

    // Library header ("Continue reading" serif + italic amber) & hero card
    expect(find.text('Continue '), findsOneWidget);
    expect(find.text('reading'), findsOneWidget);
    expect(find.text('PICKING UP WHERE YOU LEFT OFF'), findsOneWidget);
    expect(find.text('YOUR SHELF'), findsOneWidget);

    // Filter to Books via the 3-icon segmented switcher pill matching reference UI
    await tester.tap(find.byTooltip('Books'));
    await tester.pumpAndSettle();
    expect(find.text('Notes from an Orbital Almanac'), findsWidgets);

    // Open book detail -> Reader
    await tester.tap(find.text('Notes from an Orbital Almanac').last);
    await tester.pumpAndSettle();
    expect(find.text('Contents'), findsOneWidget);

    await tester.tap(find.textContaining('Continue Ch.'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Paper in Microgravity'), findsWidgets);
    expect(
      find.textContaining('bookmark becomes a tiny anchor', findRichText: true),
      findsOneWidget,
    );

    // Toggle reader chrome and back to HomeShell
    await tester.tap(find.textContaining('Good typography works the same way'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    expect(find.text('Speed Read'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Discover tab (2nd tab in dock — tap Semantics label "Discover")
    await tester.tap(find.bySemanticsLabel('Discover'));
    await tester.pumpAndSettle();
    expect(find.text('Discover'), findsWidgets);
    expect(find.text('Top picks'), findsOneWidget);
    expect(find.text('Royal Road'), findsOneWidget);

    // Tap Offline Demo Feed -> opens InAppBrowserScreen -> select book -> Add Novel sheet -> Library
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

    // Stats tab
    await tester.tap(find.bySemanticsLabel('Stats'));
    await tester.pumpAndSettle();
    expect(find.text('Reading stats'), findsOneWidget);
    expect(find.text('Custom'), findsOneWidget);

    // Open dedicated Reading progress / Achievements screen (55 badges) & Rank style picker
    await tester.tap(find.text('Adept').first);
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
