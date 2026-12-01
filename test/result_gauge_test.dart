import 'package:flutter_test/flutter_test.dart';
import 'package:mystore/home/hub_menu.dart';

void main() {
  test('結果頁量表：只分「第一次／差不多／比上次好」，不會指向變差', () {
    expect(resultLevel(null, '第一次的紀錄，下次可以跟今天比一比！'), 'first');
    // 各遊戲「進步」時的句子
    for (final s in ['比上次快了 12 秒！', '比上次多吐了 1.2 秒！', '一口氣比上次長了 0.5 秒！', '記憶比上次進步了 10%！', '手比上次穩了 3 分！', '比上次多練了 2 回！']) {
      expect(resultLevel({'x': 1}, s), 'better', reason: s);
    }
    // 沒進步、或今天比較累：一樣指在中間
    for (final s in ['跟上次差不多，每次練習都算數！', '跟上次一樣穩！', '今天手比較累，休息一下也很好。', '慢慢拼，聊聊以前的事最重要。']) {
      expect(resultLevel({'x': 1}, s), 'same', reason: s);
    }
  });
}
