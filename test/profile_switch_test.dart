import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mystore/core/hub_store.dart';
import 'package:mystore/main.dart' as app;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('a shared tablet opens the chooser and can switch profiles from home', (tester) async {
    SharedPreferences.setMockInitialValues({
      'hub_profiles': '[{"id":"A","name":"阿秀"},{"id":"B","name":"阿明"}]',
      'hub_current': 'A',
      'mystore_hub_v1_A': '{"id":"A","tutorial":true}',
      'mystore_hub_v1_B': '{"id":"B","tutorial":true}',
    });
    app.main();
    Future<void> waitForText(String label) async {
      for (var frame = 0; frame < 100 && find.text(label).evaluate().isEmpty; frame++) {
        await tester.pump(const Duration(milliseconds: 20));
      }
      expect(find.text(label), findsOneWidget);
    }

    await waitForText('誰要練習呢？');
    await tester.tap(find.text('阿明'));
    await waitForText('阿明，您好！');
    expect(HubStore.profileId, 'B');
    await tester.tap(find.text('換人'));
    await waitForText('誰要練習呢？');
    await tester.tap(find.text('阿秀'));
    await waitForText('阿秀，您好！');
    expect(HubStore.profileId, 'A');
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
