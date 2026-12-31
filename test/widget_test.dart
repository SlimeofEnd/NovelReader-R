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
  testWidgets('Library renders, filters, opens novel detail, reader, and tabs',
      (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final controller = await _createTestController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(NovelReaderApp(controller: controller));
    await tester.pumpAndSettle();

    // Library header & starter shelf visible
    expect(find.text('Your shelf'), findsOneWidget);
    expect(find.text('The Lantern Coast'), findsWidgets);

    // Light the reading lamp
    await tester.tap(find.text('Lamp lit'));
    await tester.pump();
    expect(controller.isLampLitToday, isTrue);

    // Filter to Books only
    await tester.tap(find.widgetWithText(ChoiceChip, 'Books'));
    await tester.pumpAndSettle();
    expect(find.text('Notes from an Orbital Almanac'), findsWidgets);

    // Open book detail -> Reader
    await tester.tap(find.text('Notes from an Orbital Almanac').last);
    await tester.pumpAndSettle();
    expect(find.text('Contents'), findsOneWidget);
    expect(find.text('Story so far'), findsOneWidget);

    await tester.tap(find.textContaining('Continue Ch.'));
    await tester.pumpAndSettle();
    // Reader displays chapter text (paragraph 0 uses drop-cap RichText)
    expect(find.textContaining('Paper in Microgravity'), findsWidgets);
    expect(
      find.textContaining('bookmark becomes a tiny anchor', findRichText: true),
      findsOneWidget,
    );

    // Toggle reader chrome by tapping paragraph and open Display sheet
    await tester.tap(find.textContaining('Good typography works the same way'));
    await tester.pumpAndSettle();
    expect(find.text('Speed Read'), findsOneWidget);
    expect(find.text('Display'), findsOneWidget);

    // Navigate back to HomeShell and check Stats tab shows 55 badges
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Stats'));
    await tester.pumpAndSettle();
    expect(find.text('Reading stats'), findsOneWidget);
    expect(find.textContaining('/ 55)'), findsOneWidget);

    // Check Notebook & Vocab tab
    await tester.tap(find.text('Notebook'));
    await tester.pumpAndSettle();
    expect(find.text('Notebook & Vocab'), findsOneWidget);
    await tester.tap(find.text('Flashcards'));
    await tester.pumpAndSettle();
    expect(find.text('Mini-game quiz'), findsOneWidget);

    // Check Settings tab
    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Paper Theme'), findsOneWidget);
    expect(find.text('Capability & Adapter Hub'), findsOneWidget);
  });
}
