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
import 'dart:math';
import 'package:mystore/games/happy_grid/store/find_game_prep.dart';
import 'package:mystore/games/happy_grid/store/recipe_data.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('反應更新不改變記憶後驗，均勻影像歧義度最高', () {
    final m=MolePosterior();
    final prior=[...m.memory];
    m.update(m.reaction,2,2,2);
    expect(m.memory,prior);
    expect(m.reaction.last,greaterThan(m.reaction.first));
    expect(m.reaction.reduce((a,b)=>a+b),closeTo(1,1e-8));
    for(final n in [3,4,5]) {
      expect(PuzzlePreview.ambiguity(List.filled(5400,128),n),1.0);
    }
  });
  test('記憶打地鼠七級參數、對照組B階梯法', () {
    expect(List.generate(7, (i) => MoleConfig.at(i + 1).positions), [1, 2, 3, 4, 5, 6, 7]);
    expect(List.generate(7, (i) => MoleConfig.at(i + 1).reactionWindowMs),
        [5500, 4000, 3500, 3000, 2500, 2000, 1500]);
    // 記憶觀察時間固定，不隨難度改變（與反應窗口拆開）
    expect(List.generate(7, (i) => MoleConfig.at(i + 1).memoryObserveMs),
        [3000, 3000, 3000, 3000, 3000, 3000, 3000]);
    expect(List.generate(7, (i) => MoleConfig.at(i + 1).kinds), [1, 1, 2, 2, 3, 4, 4]);
    expect(MoleConfig.at(0).positions, 1);
    expect(MoleConfig.at(99).positions, 7);
    // 對照組 B：連對 3 升、連錯 2 降，夾在 1–7 級
    final b = MoleStaircase(3);
    expect([b.answer(true), b.answer(true), b.answer(false)], [0, 0, 0]);
    expect(b.level, 3);
    expect([b.answer(true), b.answer(true), b.answer(true)], [0, 0, 1]);
    expect(b.level, 4);
    expect([b.answer(false), b.answer(false)], [0, -1]);
    expect(b.level, 3);
  });
  test('拼圖：長得一樣的拼塊互換也算拼好，不同的不算', () {
    // 2×2：左上、右上是同一片平坦沙地（灰階 128），下面兩塊完全不同
    final px = List<int>.generate(5400, (i) {
      final x = i % 90, y = i ~/ 90;
      if (y < 30) return 128 + (x % 3); // 細微紋理，肉眼看不出差別
      return x < 45 ? 20 : 230;
    });
    final same = PuzzlePreview.lookalike(px, 2);
    expect(same.contains(0 * 100 + 1), isTrue);
    expect(same.contains(1 * 100 + 0), isTrue);
    expect(same.contains(2 * 100 + 3), isFalse);
    expect(same.contains(0 * 100 + 2), isFalse);
  });
  test('拼圖難度：答錯降一級、連續答對三次升一級（跨次累計，舊版紀錄不計入）', () {
    expect([for (int i = 1; i <= 4; i++) PuzzleDifficulty.size(i)], [2, 3, 4, 5]);
    const ok1 = {'mode': 'puzzle_3_levels_v1', 'level': 1, 'ok': true};
    const ok2 = {'mode': 'puzzle_3_levels_v1', 'level': 2, 'ok': true};
    expect(PuzzleDifficulty.nextLevel(1, [], ok: true), 1);
    expect(PuzzleDifficulty.nextLevel(1, [ok1], ok: true), 1);
    expect(PuzzleDifficulty.nextLevel(1, [ok1, ok1], ok: true), 2);
    expect(PuzzleDifficulty.nextLevel(1, [{'level': 1, 'ok': true}, ok1], ok: true), 1);
    expect(PuzzleDifficulty.nextLevel(2, [ok1, ok1, ok2], ok: true), 2);
    expect(PuzzleDifficulty.nextLevel(2, [ok2, {'mode': 'puzzle_3_levels_v1', 'level': 2, 'ok': false}, ok2], ok: true), 2);
    expect(PuzzleDifficulty.nextLevel(4, [{'mode': 'puzzle_3_levels_v1', 'level': 4, 'ok': true}, {'mode': 'puzzle_3_levels_v1', 'level': 4, 'ok': true}], ok: true), 4);
    expect(PuzzleDifficulty.nextLevel(3, [ok2, ok2], ok: false), 2);
    expect(PuzzleDifficulty.nextLevel(1, [], ok: false), 1);
    expect(PuzzleDifficulty.isOk(3, 18), isTrue);
    expect(PuzzleDifficulty.isOk(3, 19), isFalse);
  });

  test('備料干擾項：6 個、不含正確與其他版本食材、三策略皆然', () {
    for (final recipe in prepRecipes) {
      final excluded = {
        for (final e in recipe.ingredients) e.name,
        ...recipe.variantIngredientNames,
      };
      for (final strategy in PrepStrategy.values) {
        final d = chooseDistractors(recipe, prepIngredients, strategy, Random(3));
        expect(d.length, 6);
        expect(d.map((e) => e.name).toSet().length, 6);
        expect(d.any((e) => excluded.contains(e.name)), isFalse);
      }
    }
    expect(prepIngredients.length, greaterThanOrEqualTo(15));
    expect(prepRecipes.length, inInclusiveRange(8, 10));
  });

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
