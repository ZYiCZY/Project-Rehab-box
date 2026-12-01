import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mystore/core/hub_store.dart';
import 'package:mystore/home/memory_short.dart';
import 'package:mystore/main_game.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('an unreadable profile cache cannot reuse the previous opening', () async {
    SharedPreferences.setMockInitialValues({
      'memory_open_A': '{"date":"today","text":"A 的旁白"}',
      'memory_ai_B': 'invalid',
    });
    HubStore.profileId = 'A';
    await MemoryStore.load();
    expect(MemoryStore.opening, 'A 的旁白');
    HubStore.profileId = 'B';
    await MemoryStore.load();
    expect(MemoryStore.opening, isNull);
    expect(MemoryStore.ai, isEmpty);
  });

  testWidgets('photo narration and question remain readable in large type', (tester) async {
    final photo = MemoryStore.demo.first;
    const caption = '這是一張家人喜歡的照片，我們一起慢慢看，想到什麼都可以聊一聊。';
    const question = '看到這張照片，您想到什麼？';
    SharedPreferences.setMockInitialValues({
      'memory_ai_A': '{"${photo.key}":{"line":"$caption","ask":"$question"}}',
    });
    HubStore.profileId = 'A';
    final game = MyStoreGame()..isReadAloudOn = false;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: MemoryShort(game: game))));
    await tester.pumpAndSettle();
    await tester.tap(find.text('開始看 ›'));
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(find.text(caption)).maxLines, isNull);
    expect(tester.widget<Text>(find.text(question)).overflow, isNot(TextOverflow.ellipsis));
    expect(find.text('再聽一次'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
