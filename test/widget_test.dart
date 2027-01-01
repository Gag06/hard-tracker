import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:hard_tracker/challenge.dart';
import 'package:hard_tracker/main.dart';

void main() {
  test('counts days and finds a missed one', () {
    final c = Challenge()..begin(DateTime(2027, 1, 1, 15));
    expect(c.today(DateTime(2027, 1, 1, 23)), 1);
    expect(c.today(DateTime(2027, 1, 3, 1)), 3);
    for (final t in tasks) {
      c.setDone(1, t.id, true);
    }
    expect(c.missedDay(DateTime(2027, 1, 2)), null);
    expect(c.missedDay(DateTime(2027, 1, 3)), 2);
    expect(Challenge.fromJson(c.toJson()).isComplete(1), true);
  });

  test('opens progress saved before notes existed', () {
    final c = Challenge.fromJson(
      '{"start":"2026-12-31T00:00:00.000","attempt":1,"done":{"1":["read"]}}',
    );
    expect(c.isDone(1, 'read'), true);
    c.setNote(1, 'Tough one');
    expect(Challenge.fromJson(c.toJson()).notes[1], 'Tough one');
  });

  testWidgets('checklist, calendar and notes', (tester) async {
    tester.view.physicalSize = const Size(400, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const HardTrackerApp());
    await tester.tap(find.text('Start day 1 today'));
    await tester.pumpAndSettle();
    expect(find.text('of 75'), findsOneWidget);
    await tester.tap(find.text('No alcohol'));
    await tester.pumpAndSettle();
    expect(find.text('1 of 7 done'), findsOneWidget);

    await tester.tap(find.text('Calendar'));
    await tester.pumpAndSettle();
    expect(find.text('0 of 75 days done'), findsOneWidget);
    await tester.tap(find.text('1'));
    await tester.pumpAndSettle();
    expect(find.text('1 of 7 done'), findsOneWidget);

    await tester.tap(find.text('Notes for the day'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField), 'Good first day');
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('Good first day'), findsOneWidget);
  });
}
