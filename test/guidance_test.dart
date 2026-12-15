import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mystore/core/ui.dart';
import 'package:mystore/core/hub_store.dart';
import 'package:mystore/main_game.dart';
import 'package:mystore/games/breath/game_balloon.dart';
import 'package:mystore/games/breath/game_breath.dart';
import 'package:mystore/games/happy_grid/game_number.dart';
import 'package:mystore/games/happy_grid/game_mole.dart';
import 'package:mystore/games/tea/game_tea.dart';
import 'package:mystore/games/puzzle/game_puzzle.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
    'paused delays wait until resume and disposal cancels pending actions',
    (tester) async {
      final clock = ActivityClock();
      var count = 0;
      clock.wait(const Duration(seconds: 1), () => count++);
      clock.pause();
      final frozen = clock.now;
      await tester.pump(const Duration(seconds: 10));
      expect(clock.now, frozen);
      expect(count, 0);
      clock.resume();
      await tester.pump(const Duration(seconds: 2));
      expect(count, 1);
      clock.wait(const Duration(seconds: 1), () => count++);
      clock.dispose();
      await tester.pump(const Duration(seconds: 2));
      expect(count, 1);
    },
  );

  for (final id in ['tea', 'breath', 'balloon', 'number', 'mole', 'puzzle']) {
    testWidgets('$id 教學與休息不會誤記成完成', (tester) async {
      SharedPreferences.setMockInitialValues({});
      HubStore.howtoSeen.clear();
      final g = MyStoreGame()
        ..isReadAloudOn = false
        ..isSoundOn = false;
      final child = <String, Widget>{
        'tea': GameTea(game: g),
        'breath': GameBreath(game: g),
        'balloon': GameBalloon(game: g),
        'number': GameNumber(game: g),
        'mole': GameMole(game: g),
        'puzzle': GamePuzzle(game: g),
      }[id]!;
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: child)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      final clock = tester.widget<TopBar>(find.byType(TopBar)).clock!;
      expect(clock.paused, isTrue);
      await tester.tap(find.text('我知道了'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(clock.paused, isFalse);
      await tester.tap(find.text('休息一下'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 2));
      expect(clock.paused, isTrue);
      await tester.tap(find.text('繼續玩'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(clock.paused, isFalse);
      expect(HubStore.log, isEmpty);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  }
}
