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

    // Filter to Books via the library-switcher dropdown matching reference UI
    await tester.tap(find.byTooltip('Filter by type'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Books').last);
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

    // Stats tab
    await tester.tap(find.bySemanticsLabel('Stats'));
    await tester.pumpAndSettle();
    expect(find.text('Reading stats'), findsOneWidget);
    expect(find.text('Custom'), findsOneWidget);

    // Open dedicated Reading progress / Achievements screen (55 badges)
    await tester.tap(find.text('Adept').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('/ 55)'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    // Scroll Stats down to verify YOUR RHYTHM section
    await tester.drag(find.text('Reading stats'), const Offset(0, -500));
    await tester.pumpAndSettle();
    expect(find.text('YOUR RHYTHM'), findsOneWidget);

    // Settings tab (clean grouped list)
    await tester.tap(find.bySemanticsLabel('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Offline & Ad-Free'), findsOneWidget);
    expect(find.text('Reader preferences'), findsOneWidget);
    await tester.drag(find.text('Reader preferences'), const Offset(0, -500));
    await tester.pumpAndSettle();
    expect(find.text('Backup & restore'), findsOneWidget);
  });
}
