// 【負責人：張芷瑜（共用檔案，大家都可以改，改之前在群組說一聲）】
// 共用的「自動調整難度」：報告寫的規則是「答錯就降一級、連續答對 3 次升一級」。
// 依據：C01、C02、A09（依表現調整難度）。
//
// 用法（每個遊戲在判斷對錯的地方呼叫）：
//   final change = Adaptive.answer('tea', correct: true, maxLevel: 5);
//   if (change > 0) 說「升級了！」; if (change < 0) 說「我們放慢一點」;
//   目前難度：Adaptive.level('tea')
// 每次升降都會記到紀錄裡，家人頁和報告可以畫出難度變化。
import 'package:mystore/core/hub_store.dart';

class Adaptive {
  static final Map<String, int> _streak = {};

  static int level(String game) => HubStore.level[game] ?? 1;

  static void resetStreak(String game) { _streak.remove(game); }

  /// 回傳 1＝升級、-1＝降級、0＝不變
  static int answer(String game, {required bool correct, int maxLevel = 5, int upAfter = 3}) {
    final lv = level(game);
    if (correct) {
      final s = (_streak[game] ?? 0) + 1;
      _streak[game] = s;
      if (s >= upAfter && lv < maxLevel) {
        _streak[game] = 0;
        return _set(game, lv + 1);
      }
      return 0;
    }
    _streak[game] = 0;
    if (lv > 1) return _set(game, lv - 1);
    return 0;
  }

  static int _set(String game, int to) {
    final from = level(game);
    HubStore.level[game] = to;
    HubStore.log.add({'time': DateTime.now().toIso8601String(), 'game': '${game}_level', 'from': from, 'to': to});
    HubStore.save();
    return to > from ? 1 : -1;
  }
}
