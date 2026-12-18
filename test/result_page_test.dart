import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mystore/main_game.dart';
import 'package:mystore/core/hub_store.dart';
import 'package:mystore/home/hub_menu.dart';

void main() {
  testWidgets('成果頁：孫子講評＋下一個活動／回首頁，版面不會超出畫面', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(1000, 625));
    final g = MyStoreGame();
    ResultData.title = '泡茶完成！';
    ResultData.stats = [
      ['倒了幾杯', '3 杯'],
      ['手的穩定度', '82 分'],
      ['花的時間', '1 分 20 秒'],
      ['最穩的一杯', '第 2 杯'],
    ];
    ResultData.compare = '手比上次穩了 3 分！';
    ResultData.level = 'better';
    ResultData.newLetter = true;
    HubStore.queue = ['GamePuzzle'];
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: HubResult(game: g))));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('下一個活動').hitTestable(), findsOneWidget);
    expect(find.text('回首頁').hitTestable(), findsOneWidget);
    expect(find.textContaining('接下來要懷舊拼圖'), findsOneWidget);
    expect(find.text('看回憶故事').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);

    HubStore.queue = [];
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: HubResult(key: UniqueKey(), game: g))));
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('看回憶故事').hitTestable(), findsOneWidget);
    expect(find.text('再選一個活動').hitTestable(), findsOneWidget);
    expect(find.text('回首頁').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.binding.setSurfaceSize(null);
  });
}
