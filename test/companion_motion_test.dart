import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mystore/core/ui.dart';

void main() {
  Widget view(String cue, {bool reduced = false}) {
    return MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: reduced),
        child: Center(child: Companion(height: 100, cue: cue)),
      ),
    );
  }

  Finder transforms() => find.descendant(
    of: find.byType(Companion),
    matching: find.byType(Transform),
  );
  double lift(WidgetTester tester) =>
      tester.widget<Transform>(transforms().first).transform.storage[13];

  testWidgets('one welcome motion and one celebration, then rests', (
    tester,
  ) async {
    await tester.pumpWidget(view('idle'));
    await tester.pump(const Duration(milliseconds: 900));
    expect(lift(tester), closeTo(-1.2, .05));
    await tester.pumpAndSettle();
    expect(lift(tester), 0);
    await tester.pumpWidget(view('celebrate'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 310));
    expect(lift(tester), closeTo(-3.8, .05));
    await tester.pumpAndSettle();
    expect(lift(tester), 0);
    await tester.pump(const Duration(seconds: 5));
    expect(lift(tester), 0);
  });

  testWidgets('reduced motion stops transforms without hiding the art', (
    tester,
  ) async {
    await tester.pumpWidget(view('comfort'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(transforms(), findsWidgets);
    await tester.pumpWidget(view('comfort', reduced: true));
    expect(transforms(), findsNothing);
    expect(find.byType(Image), findsOneWidget);
    await tester.pumpWidget(view('thinking', reduced: true));
    await tester.pumpAndSettle();
    expect(transforms(), findsNothing);
    expect(find.byType(Image), findsOneWidget);
  });
}
