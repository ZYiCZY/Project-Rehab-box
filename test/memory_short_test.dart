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
    final game = MyStoreGame()
      ..isReadAloudOn = false
      ..isLargeFont = true;
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: MemoryShort(game: game))));
    // 短片自動播放：開場那一幕播完會自己換到第一張照片
    for (var k = 0; k < 120 && find.text('想一想：$question').evaluate().isEmpty; k++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
    // 字幕一個字一個字出來，等它全部出來
    await tester.pump(const Duration(seconds: 12));
    expect(find.text(caption), findsWidgets);
    expect(tester.widget<Text>(find.text('想一想：$question')).overflow, isNot(TextOverflow.ellipsis));
    expect(find.text('暫停'), findsOneWidget);
    await tester.tap(find.text('暫停'));
    await tester.pump();
    expect(find.text('繼續 ▶'), findsOneWidget);
    expect(tester.takeException(), isNull);
    expect(find.text('回首頁').hitTestable(), findsOneWidget);
    await tester.tap(find.text('回首頁'));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  test('長者說給家人聽的話：最新的在前面、只留最近 6 段、換人不會看到', () async {
    SharedPreferences.setMockInitialValues({});
    HubStore.profileId = 'A';
    await MemoryStore.load();
    for (var k = 0; k < 8; k++) {
      await MemoryStore.addTold({'time': '$k', 'photo': '照片$k', 'q': '問題', 'b64': 'AAAA', 'mime': 'audio/webm'});
    }
    expect(MemoryStore.told.length, MemoryStore.maxTold);
    expect(MemoryStore.told.first['time'], '7');
    await MemoryStore.removeTold(0);
    await MemoryStore.load();
    expect(MemoryStore.told.first['time'], '6');
    HubStore.profileId = 'B';
    await MemoryStore.load();
    expect(MemoryStore.told, isEmpty);
  });
}
