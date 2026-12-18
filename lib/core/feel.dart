// 【負責人：張芷瑜（共用檔案，大家都可以改，改之前在群組說一聲）】
// 新增：音效與語音（依設定「聲音」「幫我唸出題目」與「陪練角色：孫子／孫女」決定播放男聲或女聲）
// 內建所有固定台詞皆由台灣國語真人級神經語音包（edge-tts 預生成，離線秒播）播放。
// 12/15 改：AI 寫的句子（回憶短片旁白、拼圖 AI 故事、AI 開場白）改用 Gemini 語音模型唸成真人聲（AiHelper.speech），
// 在 AI 寫好時就先在背景生成；等超過 2.5 秒就先用瀏覽器 zh-TW 語音唸，不要讓長者乾等（2026-12-18 改）。
import 'dart:async';
import 'package:audioplayers/audioplayers.dart';
import 'package:mystore/main_game.dart';
import 'package:mystore/core/device_input.dart';
import 'package:mystore/core/hub_store.dart';
import 'package:mystore/core/ai.dart';
import 'package:flutter/foundation.dart';
import 'dart:convert';

class Feel {
  static AudioPlayer? _voicePlayer;
  static int _playSeq = 0;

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
    '記住數字的位置，記好了就從1開始點': 'num_start',
    '生命用完了，今天辛苦了': 'num_over',
    '這一回合全對！': 'num_perfect',
    '這一回合完成了！': 'num_done',
    '開始囉，慢慢吐氣讓熱氣球飛起來': 'balloon_start',
    '這張照片您看了比較久，我們來拼這張': 'puzzle_pick',
    '錄好了，家人會聽到喔': 'puzzle_recorded',
    '休息一下，準備好了再繼續，我在這裡等您。': 'rest',
    // 懷舊拼圖內建故事
    '放學的鐘聲響了，孩子們一路跑到巷口的柑仔店，玻璃罐裡的糖果亮晶晶的……': 'puzzle_story_0',
    '鍋子一熱，雞蛋滑進去「滋」的一聲，番茄的香味飄滿整間廚房……': 'puzzle_story_1',
    '午後的客廳，茶壺冒著白煙，大家坐在小圓桌旁邊，聊著今天巷口的新鮮事……': 'puzzle_story_2',
    '傍晚的巷子裡，鄰居搬出板凳乘涼，孩子們跑來跑去，媽媽在門口喊回家吃飯……': 'puzzle_story_3',
    '隔壁的門總是開著，走進去就有人招呼「呷飽未？」……': 'puzzle_story_4',
    '一家人圍在客廳，電視開著，桌上擺著水果，大家有說有笑……': 'puzzle_story_5',
    '看著這張照片，好像又回到了那一天……': 'puzzle_story_user',
    // 回憶短片內建示範照片／使用者預設／結尾／孫子的信
    '巷口的柑仔店開著門，架上擺滿玻璃罐，門口還有一張小板凳。小時候都在柑仔店買什麼？': 'short_demo_0',
    '小時候都在柑仔店買什麼？': 'short_demo_0_ask',
    '午後的陽光照進客廳，藤椅、老收音機、熱水瓶都還在老位置。以前家裡也有收音機嗎？': 'short_demo_1',
    '以前家裡也有收音機嗎？': 'short_demo_1_ask',
    '窗邊的小桌擺著茶壺和茶杯，兩張椅子，好像在等人來泡茶。以前常跟誰一起泡茶？': 'short_demo_2',
    '以前常跟誰一起泡茶？': 'short_demo_2_ask',
    '這是家人特別為您選的照片。慢慢看，想到什麼都可以說說看。看到這張照片，您想到什麼？': 'short_user_full',
    '看到這張照片，您想到什麼？': 'short_user_ask',
    '明天練習完，還有新的回憶喔！': 'short_end_0',
    '阿嬤，我下個月要去台北念書了。我會寫信給你，你每天練習，就能收到下一封喔！': 'letter_1',
    '阿嬤，台北好多人！我在宿舍樓下找到一間柑仔店，跟我們巷口那間好像。老闆問我最喜歡吃什麼……': 'letter_2',
    '柑仔店老闆說他小時候也住在我們那條巷子！他問：「你阿嬤是不是煮番茄炒蛋很好吃的那位？」': 'letter_3',
    '老闆請我喝茶，說這是他媽媽教的泡法。我拍了照片，下一封信寄給你看。': 'letter_4',
    '阿嬤，照片裡是老闆小時候和你在巷口的合照！他說等過年，要回來找你泡茶。我也要一起回去！': 'letter_5',
  };

  static String _normalize(String raw) => raw
      .trim()
      .replaceAll(RegExp(r'\s+'), ' ')
      .replaceAllMapped(RegExp(r'([，。！？；：、」])\s+'), (m) => m[1]!)
      .replaceAll('！。', '！')
      .replaceAll(RegExp(r'。+'), '。');

  /// 依台詞對應內建真人語音檔 key；若為無法預期的客製化 AI／家人文字才回傳 null。
  static String? resolveClip(String raw) {
    final text = _normalize(raw);
    final exact = _clips[text];
    if (exact != null) return exact;

    // 1. 優先比對全部 7 款遊戲的「怎麼玩？」（避免被「我記好了」「打到」「完成」等短字串攔截）
    if (text.contains('翻開兩張相同的食材')) return 'howto_grocery';
    if (text.contains('先看清楚每個數字的位置')) return 'howto_number';
    if (text.contains('洞口先露出帽子')) return 'howto_mole';
    if (text.contains('把手機橫拿，像拿茶壺一樣')) return 'howto_tea';
    if (text.contains('點兩塊，它們就會交換位置')) return 'howto_puzzle';
    if (text.contains('噘起嘴，對著手機下方的麥克風')) return 'howto_breath';
    if (text.contains('對著手機麥克風吐氣，熱氣球就往上飛')) return 'howto_balloon';

    // 2. 首頁教學第 1 步
    if (text.endsWith('按橘色按鈕，我陪您玩一個活動。')) return 'tut1';

    // 3. 首頁 7 款活動邀請
    if (text.contains('陪我去柑仔店')) return 'invite_store';
    if (text.contains('一起泡杯茶')) return 'invite_tea';
    if (text.contains('一起拼照片')) return 'invite_puzzle';
    if (text.contains('記住幾個號碼')) return 'invite_number';
    if (text.contains('菜園有地鼠')) return 'invite_mole';
    if (text.contains('做呼吸練習')) return 'invite_breath';
    if (text.contains('讓熱氣球飛起來')) return 'invite_balloon';

    // 4. 巷口柑仔店（點菜、記食材、翻牌、提示、配對、完成）
    if (text.contains('今天想吃番茄炒蛋')) return 'eat_tomato_egg';
    if (text.contains('今天想吃炒高麗菜')) return 'eat_fried_cabbage';
    if (text.contains('今天想吃蔥花蛋')) return 'eat_onion_egg';
    if (text.contains('今天想吃')) return 'grocery_eat';
    if (text.startsWith('番茄炒蛋要用')) return 'memo_tomato_egg';
    if (text.startsWith('炒高麗菜要用')) return 'memo_fried_cabbage';
    if (text.startsWith('蔥花蛋要用')) return 'memo_onion_egg';
    if (text.contains('這次牌變多了')) return 'grocery_intro_up';
    if (text.contains('這次牌少一點')) return 'grocery_intro_down';
    if (text.contains('先記住食材的位置')) return 'grocery_intro';
    if (text.contains('亮起來了')) return 'grocery_hint_one';
    if (text.contains('一起找找看')) return 'grocery_hint_pair';
    if (text.contains('可以煮番茄炒蛋了')) return 'grocery_done_tomato_egg';
    if (text.contains('可以煮炒高麗菜了')) return 'grocery_done_fried_cabbage';
    if (text.contains('可以煮蔥花蛋了')) return 'grocery_done_onion_egg';
    if (text.contains('全部配對完成')) return 'grocery_done';
    if (text.contains('配對成功')) return 'grocery_match';

    // 5. 數字記憶找數字提示
    final findMatch = RegExp(r'^要找的是([1-9])，再偷看一眼$').firstMatch(text);
    if (findMatch != null) return 'num_find_${findMatch.group(1)}';

    // 6. 節奏打地鼠（回合與講評）
    final moleRound = RegExp(r'^第\s*([1-4])\s*回，先聽節拍$').firstMatch(text);
    if (moleRound != null) return 'mole_round_${moleRound.group(1)}';
    if (text.contains('先聽節拍')) return 'mole_beat';
    if (text.contains('下一回節拍快一點')) return 'mole_great_faster';
    if (text.contains('下一回我們放慢一點')) return 'mole_slow_down';
    if (text.contains('這一回打到') && text.contains('好厲害')) return 'mole_great';
    if (text.contains('打到') && text.contains('很不錯')) return 'mole_ok';
    if (text.contains('打到') && text.contains('慢慢來')) return 'mole_slow';

    // 7. 成果頁講評（coachLine）
    if (text.contains('接下來要')) return 'result_next';
    if (text.contains('做好了！謝謝您陪我找食材')) return 'result_dish_done';
    if (text.contains('謝謝您陪我玩，想休息也可以')) return 'result_done';
    if (text.contains('第一次玩就完成了')) return 'result_first';
    if (text.contains('有進步喔')) return 'result_better';
    if (text.contains('跟上次一樣穩')) return 'result_same';

    // 8. 回憶短片開場白（帶動態遊戲數）
    if (text.contains('送您一段回憶') && text.contains('比上次進步')) return 'short_open_up';
    if (text.contains('送您一段回憶') && text.contains('辛苦了')) return 'short_open_done';
    if (text.contains('送您一段回憶')) return 'short_open_0';

    // 9. 首頁一般問候保底
    if (text.contains('早安') || text.contains('午安') || text.contains('下午好') || text.contains('晚安') || text.contains('您好！')) return 'home_greet';

    return null;
  }

  static void sfx(MyStoreGame g, String kind) {
    if (g.isSoundOn) DeviceInput.tone(kind);
  }

  /// 一般題目與陪練提示：依「幫我唸出題目」開關決定是否發聲
  static void say(MyStoreGame g, String text) {
    if (!g.isReadAloudOn) return;
    _speakResolved(text);
  }

  /// 獎勵內容（回憶短片旁白、懷舊拼圖故事）：只要「聲音」開著就唸。
  /// [ai] 為 true 表示這句是 AI 寫的：只接受「一字不差」的內建錄音，否則用 Gemini 真人語音，
  /// 不用關鍵字去套「意思接近」的錄音（避免字幕和聲音講的不一樣）。
  static void sayAlways(MyStoreGame g, String text, {bool ai = false}) {
    if (!g.isSoundOn) return;
    _speakResolved(text, ai: ai);
  }

  static void _speakResolved(String text, {bool ai = false}) {
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    final key = clipFor(trimmed, ai: ai);
    if (key != null) {
      unawaited(playVoiceClip(key));
      return;
    }
    unawaited(_playTts(trimmed));
  }

  /// 這句話要播哪個內建錄音：AI 寫的句子只接受一字不差的錄音
  static String? clipFor(String text, {bool ai = false}) => ai ? _clips[_normalize(text)] : resolveClip(text);

  // ===== AI 寫的句子：Gemini 真人語音（先生成、存在記憶體，播的時候不用等） =====
  static final _tts = <String, List<int>>{};
  static final _ttsPending = <String, Future<List<int>?>>{};
  static String _ttsKey(String text) => '${HubStore.isGirlCompanion ? 'girl' : 'boy'}|${_normalize(text)}';

  /// 在背景先請 Gemini 唸好（AI 剛寫好句子時呼叫）；已經有內建錄音的句子不用
  static Future<List<int>?> prefetch(String text, {bool ai = true}) {
    final t = text.trim();
    if (t.isEmpty || AiHelper.key.isEmpty) return Future.value(null);
    if (clipFor(t, ai: ai) != null) return Future.value(null);
    final k = _ttsKey(t);
    final done = _tts[k];
    if (done != null) return Future.value(done);
    return _ttsPending.putIfAbsent(k, () async {
      final wav = await AiHelper.speech(t, female: HubStore.isGirlCompanion);
      _ttsPending.remove(k);
      if (wav != null) {
        if (_tts.length >= 24) _tts.remove(_tts.keys.first); // 只留最近 24 句，避免吃太多記憶體
        _tts[k] = wav;
      }
      return wav;
    });
  }

  static bool hasTts(String text) => _tts.containsKey(_ttsKey(text.trim()));

  static Future<void> _playTts(String text) async {
    final seq = ++_playSeq;
    DeviceInput.stopSpeak();
    try {
      await _voicePlayer?.stop();
    } catch (_) {}
    // AI 語音最多等 2.5 秒；等不到就立刻用瀏覽器 zh-TW 語音唸（不再靜默等），
    // 背景生成好的版本會進快取，下次同一句直接播真人聲。
    final wav = await prefetch(text, ai: true).timeout(const Duration(milliseconds: 2500), onTimeout: () => null);
    if (seq != _playSeq) return;
    if (wav == null) {
      DeviceInput.speak(text, female: HubStore.isGirlCompanion);
      return;
    }
    try {
      _voicePlayer ??= AudioPlayer()..audioCache = AudioCache(prefix: '');
      final src = kIsWeb ? UrlSource('data:audio/wav;base64,${base64Encode(wav)}') : BytesSource(Uint8List.fromList(wav), mimeType: 'audio/wav');
      await _voicePlayer!.play(src);
      if (seq == _playSeq) await _voicePlayer!.setPlaybackRate(1.15);
    } catch (_) {}
  }

  /// 循序播放內建語音檔（先 await stop 再 play 避免網頁 AbortError，絕不回退到機械音）
  static Future<void> playVoiceClip(String key) async {
    final seq = ++_playSeq;
    DeviceInput.stopSpeak();
    final gender = HubStore.isGirlCompanion ? 'girl' : 'boy';
    try {
      _voicePlayer ??= AudioPlayer()..audioCache = AudioCache(prefix: '');
      await _voicePlayer!.stop();
      if (seq != _playSeq) return;
      await _voicePlayer!.play(AssetSource('lib/assets/audio/voice/$gender/$key.mp3'));
      if (seq == _playSeq) await _voicePlayer!.setPlaybackRate(1.15);
    } catch (_) {}
  }

  static void _stopClip() {
    _playSeq++;
    try {
      _voicePlayer?.stop().catchError((_) {});
    } catch (_) {}
  }

  static void quiet() {
    _stopClip();
    DeviceInput.stopSpeak();
  }
}
