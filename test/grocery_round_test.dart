import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mystore/main_game.dart';
import 'package:mystore/games/happy_grid/store/find_game_card.dart';

void main() {
  testWidgets('同一道菜重玩會重置，翻一張可提示，休息後仍可繼續', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1000, 625));
    final game = MyStoreGame()
      ..isSoundOn = false
      ..isReadAloudOn = false
      ..roundHint = 3
      ..roundWrong = 4
      ..generateNewOrder();
    Future<void> start() async {
      await tester.pumpWidget(MaterialApp(home: Scaffold(
        body: FindGameCard(key: UniqueKey(), game: game),
      )));
      await tester.pump(const Duration(milliseconds: 700)); await tester.pump();
      expect(game.roundHint, 0);
      expect(game.roundWrong, 0);
      expect(game.cardStart, isNull);
      expect(find.text('我記好了'), findsOneWidget);
    }

    await start();
    await tester.tap(find.text('我記好了'));
    await tester.pump(const Duration(milliseconds: 700)); await tester.pump();
    await tester.tap(find.byKey(const ValueKey('ingredient-0')));
    await tester.pump(const Duration(milliseconds: 700)); await tester.pump();
    await tester.tap(find.text('看提示'));
    await tester.pump(const Duration(milliseconds: 700)); await tester.pump();
    expect(find.textContaining('亮起來了'), findsOneWidget);
    expect(game.roundHint, 1);
    await tester.tap(find.text('休息一下'));
    await tester.pump(const Duration(milliseconds: 700)); await tester.pump();
    await tester.tap(find.text('繼續翻牌'));
    await tester.pump(const Duration(milliseconds: 700)); await tester.pump();
    expect(find.text('看提示'), findsOneWidget);
    expect(game.playLog, isEmpty);
    await start();
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
