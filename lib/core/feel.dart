// 【負責人：張芷瑜（共用檔案，大家都可以改，改之前在群組說一聲）】
// 新增：音效與語音（依設定「聲音」「幫我唸出題目」與「陪練角色：孫子／孫女」決定播放男聲或女聲）
// 固定台詞優先播內建台灣國語真人級語音包（edge-tts 預生成，離線秒播）；動態台詞退回性別對應的系統語音。
import 'package:audioplayers/audioplayers.dart';
import 'package:mystore/main_game.dart';
import 'package:mystore/core/device_input.dart';
import 'package:mystore/core/hub_store.dart';

class Feel {
  static AudioPlayer? _voicePlayer;

  static const _clips = <String, String>{
    '誰要練習呢？點自己的頭像': 'who',
    '想玩別的，按這裡自己選。': 'tut2',
    '忘記了就按「怎麼用？」，我再說一次給您聽。': 'tut3',
    '您好！我是孫子，今天我來陪您一起練習喔！': 'sample',
    '您好！我是孫女，今天我來陪您一起練習喔！': 'sample',
    '點一張牌，看看是什麼。': 'trial_1',
    '再點另一張牌。': 'trial_2',
    '兩張都是番茄，配對成功！': 'trial_3',
    '牌蓋起來囉！一次翻兩張，找出一樣的。': 'grocery_cover',
    '第1，先看食材的位置，按「我記好了」。第2，翻開兩張相同的食材，就能配成一對。第3，找不到可以按「看提示」，跟著亮起的牌點。': 'howto_grocery',
    '先看食材的位置，按「我記好了」。翻開兩張相同的食材，就能配成一對。找不到可以按「看提示」，跟著亮起的牌點。': 'howto_grocery',
    '第1，先看清楚每個數字的位置。第2，從 1 開始，照順序點數字。第3，點錯時會再顯示一次，慢慢看就好。': 'howto_number',
    '先看清楚每個數字的位置。從 1 開始，照順序點數字。點錯時會再顯示一次，慢慢看就好。': 'howto_number',
    '第1，先聽「咚、咚」的鼓聲，跟著數 4 拍。第2，洞口先露出帽子，就準備好。第3，「咚」一聲地鼠冒出來，就點牠！': 'howto_mole',
    '先聽「咚、咚」的鼓聲，跟著數 4 拍。洞口先露出帽子，就準備好。「咚」一聲地鼠冒出來，就點牠！': 'howto_mole',
    '第1，把手機橫拿，像拿茶壺一樣。第2，慢慢往前傾斜，把茶倒到杯子上的那條線。第3，倒到線就把手機轉回來。手越穩，茶面越平。': 'howto_tea',
    '把手機橫拿，像拿茶壺一樣。慢慢往前傾斜，把茶倒到杯子上的那條線。倒到線就把手機轉回來。手越穩，茶面越平。': 'howto_tea',
    '第1，先選一張照片。第2，點兩塊，它們就會交換位置，把照片拼回來。第3，拼好之後，聊聊這張照片的故事。': 'howto_puzzle',
    '先選一張照片。點兩塊，它們就會交換位置，把照片拼回來。拼好之後，聊聊這張照片的故事。': 'howto_puzzle',
    '第1，噘起嘴，對著手機下方的麥克風。第2，慢慢、長長地吐氣，球就會升起來。第3，照畫面的提示吸氣、吐氣，一關一關練。': 'howto_breath',
    '噘起嘴，對著手機下方的麥克風。慢慢、長長地吐氣，球就會升起來。照畫面的提示吸氣、吐氣，一關一關練。': 'howto_breath',
    '第1，對著手機麥克風吐氣，熱氣球就往上飛。第2，輕輕吹飛低低的，用力吹飛高高的。第3，碰到星星就收起來；不吹會慢慢降下來。': 'howto_balloon',
    '對著手機麥克風吐氣，熱氣球就往上飛。輕輕吹飛低低的，用力吹飛高高的。碰到星星就收起來；不吹會慢慢降下來。': 'howto_balloon',
    '記住數字的位置，記好了就從1開始點': 'num_start',
    '生命用完了，今天辛苦了': 'num_over',
    '這一回合全對！': 'num_perfect',
    '這一回合完成了！': 'num_done',
    '開始囉，慢慢吐氣讓熱氣球飛起來': 'balloon_start',
    '錄好了，家人會聽到喔': 'puzzle_recorded',
    '這張照片您看了比較久，我們來拼這張': 'puzzle_pick',
    '休息一下，準備好了再繼續，我在這裡等您。': 'rest',
  };

  static String? _resolveClip(String text) {
    final exact = _clips[text];
    if (exact != null) return exact;
    if (text.endsWith('按橘色按鈕，我陪您玩一個活動。')) return 'tut1';
    final findMatch = RegExp(r'^要找的是([2-9])，再偷看一眼$').firstMatch(text);
    if (findMatch != null) return 'num_find_${findMatch.group(1)}';
    if (text.contains('先聽節拍')) return 'mole_beat';
    if (text.contains('配對成功')) return 'grocery_match';
    if (text.contains('今天想吃')) return 'grocery_eat';
    if (text.contains('亮起') || text.contains('看提示')) return 'grocery_hint';
    if (text.contains('我記好了') || text.contains('先記住')) return 'grocery_intro';
    if (text.contains('早安') || text.contains('午安') || text.contains('下午好') || text.contains('晚安') || text.contains('您好！')) return 'home_greet';
    if (text.contains('進步') || text.contains('比上次') || text.contains('辛苦') || text.contains('完成') || text.contains('保持') || text.contains('厲害') || text.contains('真好')) return 'result_great';
    return null;
  }

  static void sfx(MyStoreGame g, String kind) {
    if (g.isSoundOn) DeviceInput.tone(kind);
  }

  static void say(MyStoreGame g, String text) {
    if (!g.isReadAloudOn) return;
    final trimmed = text.trim();
    final key = _resolveClip(trimmed);
    if (key != null) {
      playVoiceClip(key, fallbackText: trimmed);
      return;
    }
    _stopClip();
    DeviceInput.speak(trimmed, female: HubStore.isGirlCompanion);
  }

  static void playVoiceClip(String key, {String? fallbackText}) {
    DeviceInput.stopSpeak();
    final gender = HubStore.isGirlCompanion ? 'girl' : 'boy';
    try {
      _voicePlayer ??= AudioPlayer()..audioCache = AudioCache(prefix: '');
      _voicePlayer!.stop().catchError((_) {});
      _voicePlayer!
          .play(AssetSource('lib/assets/audio/voice/$gender/$key.mp3'))
          .catchError((_) {
        if (fallbackText != null) {
          DeviceInput.speak(fallbackText, female: HubStore.isGirlCompanion);
        }
      });
    } catch (_) {
      if (fallbackText != null) {
        DeviceInput.speak(fallbackText, female: HubStore.isGirlCompanion);
      }
    }
  }

  static void _stopClip() {
    try {
      _voicePlayer?.stop().catchError((_) {});
    } catch (_) {}
  }

  static void quiet() {
    _stopClip();
    DeviceInput.stopSpeak();
  }
}
