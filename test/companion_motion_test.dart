import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mystore/core/ui.dart';

void main() {
  testWidgets('portrait stays in place while expressions change', (tester) async {
    Widget view(String cue) => MaterialApp(
      home: Center(child: Companion(height: 100, cue: cue)),
    );
    final image = find.descendant(
      of: find.byType(Companion),
      matching: find.byType(Image),
    );
    final transforms = find.descendant(
      of: find.byType(Companion),
      matching: find.byType(Transform),
    );

    await tester.pumpWidget(view('idle'));
    final idle = tester.widget<Image>(image).image;
    final center = tester.getCenter(image);
    final images = <ImageProvider>{idle};
    for (final cue in ['thinking', 'comfort', 'celebrate']) {
      await tester.pumpWidget(view(cue));
      await tester.pumpAndSettle();
      expect(tester.getCenter(image), center);
      expect(transforms, findsNothing);
      expect(images.add(tester.widget<Image>(image).image), isTrue);
    }
  });
}
