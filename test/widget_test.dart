import 'package:flutter_test/flutter_test.dart';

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

  testWidgets('starts and ticks a task', (tester) async {
    await tester.pumpWidget(const HardTrackerApp());
    await tester.scrollUntilVisible(find.text('Start day 1 today'), 100);
    await tester.tap(find.text('Start day 1 today'));
    await tester.pump();
    expect(find.text('of 75'), findsOneWidget);
    await tester.ensureVisible(find.text('No alcohol'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('No alcohol'));
    await tester.pumpAndSettle();
    expect(find.text('1 of 7 done'), findsOneWidget);

    await tester.ensureVisible(find.text('Calendar'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Calendar'));
    await tester.pumpAndSettle();
    expect(find.text('0 of 75 days done'), findsOneWidget);
    await tester.tap(find.text('1'));
    await tester.pumpAndSettle();
    expect(find.text('1 of 7 done'), findsOneWidget);
  });
}
