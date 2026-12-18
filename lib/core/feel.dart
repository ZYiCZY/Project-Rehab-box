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
import 'package:mystore/core/voice.dart';
import 'package:flutter/foundation.dart';
import 'dart:convert';

class Feel {
  static AudioPlayer? _voicePlayer;
  static int _playSeq = 0;
  static int _playingSeq = 0; // 目前真的在播的那一句（播完事件只關掉它自己，不誤關下一句）
  static Timer? _ttsTimer;

  /// 現在有沒有在唸（內建錄音／AI 語音／瀏覽器 TTS 都算；等 AI 語音生成時也算，
  /// 這樣「停止」按鈕在等待期間也能按）。UI 可用 ValueListenableBuilder 顯示
  /// 說話中指示，點按呼叫 Feel.quiet() 停止。瀏覽器 TTS 沒有播完通知，
  /// 那條路徑用字數估時間自動熄滅，可能比實際早／晚一點。
  static final isSpeaking = ValueNotifier<bool>(false);

  static AudioPlayer _player() {
    if (_voicePlayer == null) {
      _voicePlayer = AudioPlayer()..audioCache = AudioCache(prefix: '');
      _voicePlayer!.onPlayerComplete.listen((_) {
        if (_playingSeq == _playSeq) isSpeaking.value = false;
      });
    }
    return _voicePlayer!;
  }

  /// 讓家人錄音（Voice.play）開始前先停掉旁白，避免兩個播放器同時出聲。
  /// 只註冊一次；旁白能播就代表 Feel 已被用過，所以註冊一定來得及。
  static void _register() {
    Voice.onPlayStart ??= _stopNarration;
    DeviceInput.onNarrationEnd ??= () {
      if (_playingSeq == _playSeq) isSpeaking.value = false;
    };
  }

  /// 網頁版：走已解鎖的固定 <audio> 元素（見 DeviceInput.playNarration）
  static Future<void> _playWeb(String url, int seq) async {
    final (ok, _) = await DeviceInput.playNarration(url, rate: 1.15);
    if (seq != _playSeq) return; // 已被下一句／quiet 取代
    if (ok) {
      _playingSeq = seq;
    } else {
      isSpeaking.value = false;
    }
  }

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
    // 記憶打地鼠的「怎麼玩」已改版，舊 howto_mole 錄音講的是舊玩法，不再對應，改逐字唸新台詞
    if (text.contains('把手機橫拿，像拿茶壺一樣')) return 'howto_tea';
    if (text.contains('點兩塊，它們就會交換位置')) return 'howto_puzzle';
    if (text.contains('噘起嘴，對著手機下方的麥克風')) return 'howto_breath';
    if (text.contains('對著手機麥克風吐氣，熱氣球就往上飛')) return 'howto_balloon';

    // 2. 首頁教學第 1 步（橘色按鈕／深色的大按鈕兩種說法都播同一段 tut1）
    if (text.endsWith('按橘色按鈕，我陪您玩一個活動。')) return 'tut1';
    if (text.endsWith('按深色的大按鈕，我陪您玩一個活動。')) return 'tut1';
    if (text.contains('深色的大按鈕')) return 'tut1';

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

    // 6. 記憶打地鼠：新版台詞（先練反應／記住地鼠在哪幾個洞／點剛才有地鼠的洞／
    //    反應點中 x 隻、記住位置 y 個）沒有對應的預錄音，舊 mole_* 錄音講的是
    //    舊玩法的節拍台詞，故意不對應，讓它逐字唸新台詞（AI 語音／瀏覽器 TTS），
    //    字幕和聲音才會一致。等新台詞錄好再在這裡加回對應。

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
    // 新的一句（或換頁後的第一句）出現時，上一頁的聲音不該跟過來：
    // 就算這句因為關閉朗讀而不唸，也先把上一句停掉。
    if (!g.isReadAloudOn) {
      quiet();
      return;
    }
    _speakResolved(text);
  }

  /// 獎勵內容（回憶短片旁白、懷舊拼圖故事）：只要「聲音」開著就唸。
  /// [ai] 為 true 表示這句是 AI 寫的：只接受「一字不差」的內建錄音，否則用 Gemini 真人語音，
  /// 不用關鍵字去套「意思接近」的錄音（避免字幕和聲音講的不一樣）。
  static void sayAlways(MyStoreGame g, String text, {bool ai = false}) {
    if (!g.isSoundOn) {
      quiet(); // 聲音關了就安靜，包含上一句還沒唸完的
      return;
    }
    _speakResolved(text, ai: ai);
  }

  // 兒子、女兒尚未有專屬配音；不要借用孫輩音檔或機械朗讀。
  static bool get companionUsesSubtitlesOnly =>
      HubStore.companion == 'son' || HubStore.companion == 'daughter';

  static void _speakResolved(String text, {bool ai = false}) {
    if (companionUsesSubtitlesOnly) {
      _stopNarration();
      return;
    }
    final trimmed = text.trim();
    if (trimmed.isEmpty) return;
    _register();
    unawaited(Voice.stop()); // 家人錄音和旁白不能同時出聲，新旁白先停錄音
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
    if (companionUsesSubtitlesOnly || t.isEmpty || AiHelper.key.isEmpty) {
      return Future.value(null);
    }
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

  static bool hasTts(String text) =>
      !companionUsesSubtitlesOnly && _tts.containsKey(_ttsKey(text.trim()));

  static Future<void> _playTts(String text) async {
    final seq = ++_playSeq;
    _ttsTimer?.cancel();
    isSpeaking.value = true;
    DeviceInput.stopSpeak();
    try {
      await _voicePlayer?.stop();
    } catch (_) {}
    if (seq != _playSeq) return;
    // AI 語音最多等 2.5 秒；等不到就立刻用瀏覽器 zh-TW 語音唸（不再靜默等），
    // 背景生成好的版本會進快取，下次同一句直接播真人聲。
    final wav = await prefetch(text, ai: true).timeout(const Duration(milliseconds: 2500), onTimeout: () => null);
    if (seq != _playSeq) return;
    if (wav == null) {
      DeviceInput.speak(text, female: HubStore.isGirlCompanion);
      // 瀏覽器／App TTS 沒有播完通知，用字數估時間熄掉說話中指示（約每字 0.3 秒）
      _ttsTimer = Timer(Duration(milliseconds: (1200 + text.length * 300).clamp(1500, 30000).toInt()), () {
        if (seq == _playSeq) isSpeaking.value = false;
      });
      return;
    }
    if (DeviceInput.hasNarrator) {
      _register();
      return _playWeb('data:audio/wav;base64,${base64Encode(wav)}', seq);
    }
    try {
      final src = kIsWeb ? UrlSource('data:audio/wav;base64,${base64Encode(wav)}') : BytesSource(Uint8List.fromList(wav), mimeType: 'audio/wav');
      await _player().play(src);
      if (seq != _playSeq) return; // 已被下一句／quiet 取代，下一句會自己處理播放器
      _playingSeq = seq;
      await _player().setPlaybackRate(1.15);
    } catch (_) {
      if (seq == _playSeq) isSpeaking.value = false;
    }
  }

  /// 循序播放內建語音檔（先 await stop 再 play 避免網頁 AbortError，絕不回退到機械音）
  static Future<void> playVoiceClip(String key) async {
    if (companionUsesSubtitlesOnly) {
      _stopNarration();
      return;
    }
    _register();
    final seq = ++_playSeq;
    _ttsTimer?.cancel();
    isSpeaking.value = true;
    DeviceInput.stopSpeak(); // 先停瀏覽器／App TTS，避免和錄音重疊
    unawaited(Voice.stop()); // 家人錄音也停
    final gender = HubStore.isGirlCompanion ? 'girl' : 'boy';
    if (DeviceInput.hasNarrator) return _playWeb('assets/lib/assets/audio/voice/$gender/$key.mp3', seq);
    try {
      await _player().stop(); // 先停上一段錄音（同一個播放器，不會兩段一起播）
      if (seq != _playSeq) return; // 等待期間已被下一句／quiet 取代
      await _player().play(AssetSource('lib/assets/audio/voice/$gender/$key.mp3'));
      if (seq != _playSeq) return;
      _playingSeq = seq;
      await _player().setPlaybackRate(1.15);
    } catch (_) {
      if (seq == _playSeq) isSpeaking.value = false;
    }
  }

  /// 只停旁白本身（錄音播放器＋TTS），不碰家人錄音；Voice.play 開始前呼叫這個。
  static void _stopNarration() {
    _playSeq++; // 讓還在等 AI 語音／等 stop 的舊句子作廢，不會事後自己播出來
    _ttsTimer?.cancel();
    isSpeaking.value = false;
    DeviceInput.stopSpeak();
    DeviceInput.stopNarration();
    try {
      _voicePlayer?.stop().catchError((_) {});
    } catch (_) {}
  }

  /// 全部安靜：旁白錄音、AI 語音、瀏覽器／App TTS、家人錄音都停。
  /// 背景音樂不在這裡停（回憶短片自己用 Voice.stopMusic 控制，音樂本來就墊在旁白下）。
  /// 換頁、開始遊戲、按「我知道了」時呼叫。
  static void quiet() {
    _register();
    _stopNarration();
    unawaited(Voice.stop());
  }
}
