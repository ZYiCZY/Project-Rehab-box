// 【負責人：張芷瑜】
// AI 回憶短片（練習完的獎勵）
//
// 做法：
// - 今天有練習，就能看一段「回憶短片」（約 1 分鐘，自動播放）：開場白 → 3 張照片 → 孫子的信。
// - 每張照片像從相簿裡放到桌上：先是舊照片的黃黑色，慢慢「顯影」成彩色，鏡頭慢慢推近；
//   字幕一個字一個字出來，同時唸出來；有家人錄音就放家人的聲音（N20）。底下墊一首沒有歌詞的輕音樂。
// - 照片來源（依序）：家人在家人頁加的「回憶照片」→ 懷舊拼圖裡家人選的照片 → 內建示範照片。每天換一組，避免內容重複。
// - AI 做的事：看照片寫旁白和聊天問題、依今天的練習結果寫開場白（Gemini，見 lib/core/ai.dart）。
//   AI 不改照片、不合成人臉或聲音。
// - 長者不用等 AI：家人加照片時、每玩完一個遊戲時，就在背景先請 AI 寫好存起來；
//   還沒寫好、沒有金鑰或連不上時，用規則寫的句子，短片照樣能播。
// - 自動播放，但長者隨時可以「暫停」（再按「繼續」會從這張重新播）；播完停在最後，不會自己關掉，可以「再看一次」。
// - 研究用紀錄：每次看短片記一筆（看到第幾張、有沒有看完、有幾張是 AI 寫的），家人頁可以看到觀看率和隔天回來練習的比例。
//
// 依據：
// - N6 Eye2Recall：AI 依長者自己的照片發問；N7：自己的老照片最能勾起回憶；B05–B07：懷舊。
// - 社交和樂趣是長者持續玩的主要動機（Meekes 2017、Wang 2026）；內容重複是持續使用的阻礙（Geelen 2025）。
// 報告不能寫：「回憶短片能提高持續率」。沒有直接文獻，要用 DEMO 實測（觀看率、隔天回訪率）。
import 'dart:convert';
import 'package:mystore/core/avatar_images.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mystore/main_game.dart';
import 'package:mystore/core/ai.dart';
import 'package:mystore/core/feel.dart';
import 'package:mystore/core/hub_store.dart';
import 'package:mystore/core/ui.dart';
import 'package:mystore/core/voice.dart';

/// 舊照片的顏色（黃黑）→ 原本的顏色：k=0 舊照片，k=1 彩色（回憶短片和懷舊拼圖共用）
List<double> developMatrix(double k) {
  const sepia = [.393, .769, .189, 0, 0, .349, .686, .168, 0, 0, .272, .534, .131, 0, 0, 0, 0, 0, 1, 0];
  const id = [1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 0, 0, 1, 0];
  return [for (int j = 0; j < 20; j++) sepia[j] * (1 - k) + id[j] * k];
}

/// 短片裡的一張照片
class ShortPhoto {
  final String key; // 存 AI 旁白用的代號
  final String? asset; // 內建示範照片
  final String? b64; // 家人的照片（JPEG base64）
  final String line; // 沒有 AI 時的旁白
  final String ask; // 沒有 AI 時的問題
  const ShortPhoto(this.key, {this.asset, this.b64, required this.line, required this.ask});

  Uint8List? get bytes => b64 == null ? null : base64Decode(b64!);

  Widget image({BoxFit fit = BoxFit.cover}) => asset != null ? avatarImage(asset!, fit: fit) : Image.memory(bytes!, fit: fit, gaplessPlayback: true);
}

class MemoryStore {
  static String get _photosKey => 'memory_photos_${HubStore.profileId}';
  static String get _aiKey => 'memory_ai_${HubStore.profileId}';
  static String get _openKey => 'memory_open_${HubStore.profileId}';
  static String get _voiceKey => 'memory_voice_${HubStore.profileId}';
  static String get _toldKey => 'memory_told_${HubStore.profileId}';
  static const maxTold = 6; // 長者的錄音最多留最近 6 段（瀏覽器儲存空間有限）
  static const maxPhotos = 8; // 瀏覽器儲存空間有限，最多 8 張

  static List<String> photos = []; // 家人加的回憶照片（base64 JPEG）
  static List<String> puzzlePhotos = []; // 懷舊拼圖裡家人選的照片
  static Map<String, Map<String, String>> ai = {}; // 照片代號 → {line, ask}
  static String? openingDate;
  static String? opening; // 今天的 AI 開場白
  static Map<String, Map<String, String>> voices = {}; // 照片代號 → 家人錄音 {b64, mime}
  static List<Map<String, String>> told = []; // 長者在懷舊拼圖「說給家人聽」的錄音 {time, photo, q, b64, mime}

  // 內建示範照片（沒有家人照片時用），旁白照著畫面寫
  static const demo = [
    ShortPhoto('lib/assets/images/photo_alley.jpg', asset: 'lib/assets/images/photo_alley.jpg', line: '巷口的柑仔店開著門，架上擺滿玻璃罐，門口還有一張小板凳。', ask: '小時候都在柑仔店買什麼？'),
    ShortPhoto('lib/assets/images/photo_home.jpg', asset: 'lib/assets/images/photo_home.jpg', line: '午後的陽光照進客廳，藤椅、老收音機、熱水瓶都還在老位置。', ask: '以前家裡也有收音機嗎？'),
    ShortPhoto('lib/assets/images/photo_home.jpg', asset: 'lib/assets/images/photo_home.jpg', line: '窗邊的小桌擺著茶壺和茶杯，兩張椅子，好像在等人來泡茶。', ask: '以前常跟誰一起泡茶？'),
  ];

  /// 同一張照片永遠得到同一個代號（跨次開 App 也一樣）
  static String keyOf(String b64) {
    int h = 0;
    for (int i = 0; i < b64.length; i += 7) {
      h = (h * 31 + b64.codeUnitAt(i)) & 0x3fffffff;
    }
    return 'p${b64.length}_$h';
  }

  static Future<void> load() async {
    final owner = HubStore.profileId;
    final sp = await SharedPreferences.getInstance();
    if (owner != HubStore.profileId) return;
    photos = [];
    puzzlePhotos = [];
    ai = {};
    openingDate = null;
    opening = null;
    voices = {};
    told = [];
    try {
      photos = sp.getStringList(_photosKey) ?? [];
      puzzlePhotos = sp.getStringList('puzzle_photos_${HubStore.profileId}') ?? [];
      ai = (jsonDecode(sp.getString(_aiKey) ?? '{}') as Map).map((k, v) => MapEntry(k as String, Map<String, String>.from(v)));
      final o = jsonDecode(sp.getString(_openKey) ?? '{}') as Map;
      openingDate = o['date'];
      opening = o['text'];
      voices = (jsonDecode(sp.getString(_voiceKey) ?? '{}') as Map).map((k, v) => MapEntry(k as String, Map<String, String>.from(v)));
      told = [for (final e in jsonDecode(sp.getString(_toldKey) ?? '[]') as List) Map<String, String>.from(e)];
    } catch (_) {}
  }

  /// 存一段長者說的話（最新的在最前面，只留最近 maxTold 段）
  static Future<void> addTold(Map<String, String> e) async {
    final owner = HubStore.profileId;
    final cacheKey = _toldKey;
    told = [e, ...told].take(maxTold).toList();
    try {
      final sp = await SharedPreferences.getInstance();
      if (owner != HubStore.profileId) return;
      await sp.setString(cacheKey, jsonEncode(told));
    } catch (_) {}
  }

  static Future<void> removeTold(int i) async {
    final cacheKey = _toldKey;
    if (i < 0 || i >= told.length) return;
    told.removeAt(i);
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setString(cacheKey, jsonEncode(told));
    } catch (_) {}
  }

  /// 存／刪一張照片的家人錄音（v 是 null 就是刪掉）
  static Future<void> setVoice(String photoKey, Map<String, String>? v) async {
    final owner = HubStore.profileId;
    final cacheKey = _voiceKey;
    if (v == null) {
      voices.remove(photoKey);
    } else {
      voices[photoKey] = v;
    }
    try {
      final sp = await SharedPreferences.getInstance();
      if (owner != HubStore.profileId) return;
      await sp.setString(cacheKey, jsonEncode(voices));
    } catch (_) {}
  }

  static Future<void> addPhotos(List<String> add) async {
    final owner = HubStore.profileId;
    try {
      final sp = await SharedPreferences.getInstance();
      if (owner == null || owner != HubStore.profileId) return;
      photos = [...photos, ...add].take(maxPhotos).toList();
      await sp.setStringList(_photosKey, photos);
    } catch (_) {}
  }

  static Future<void> clearPhotos() async {
    final cacheKey = _photosKey;
    photos = [];
    final sp = await SharedPreferences.getInstance();
    await sp.remove(cacheKey);
  }

  static ShortPhoto _user(String b64) => ShortPhoto(keyOf(b64), b64: b64, line: '這是家人特別為您選的照片。慢慢看，想到什麼都可以說說看。', ask: '看到這張照片，您想到什麼？');

  /// 全部可以用的照片：家人的回憶照片 → 懷舊拼圖的照片 → 沒有的話用示範照片
  static List<ShortPhoto> pool() {
    final seen = <String>{};
    final out = <ShortPhoto>[];
    for (final b in [...photos, ...puzzlePhotos]) {
      final p = _user(b);
      if (seen.add(p.key)) out.add(p);
    }
    return out.isEmpty ? demo : out;
  }

  /// 今天要播的 3 張：每天換一組，避免每次都一樣
  static List<ShortPhoto> todayPick() {
    final all = pool();
    if (all.length <= 3) return all;
    final start = (HubStore.stamps.length * 3) % all.length;
    return [for (int i = 0; i < 3; i++) all[(start + i) % all.length]];
  }

  static int get readyCount => photos.where((b) => ai.containsKey(keyOf(b))).length;

  // ===== 在背景請 AI 先寫好（長者看短片時不用等） =====
  static final _preparing = <String>{};

  /// 幫還沒寫旁白的照片請 AI 寫；[only] 沒給的話，就是今天要播的那幾張
  static Future<void> prepare({List<ShortPhoto>? only, VoidCallback? onEach}) async {
    final owner = HubStore.profileId;
    if (owner == null || AiHelper.key.isEmpty || !_preparing.add(owner)) return;
    final cacheKey = _aiKey;
    try {
      final sp = await SharedPreferences.getInstance();
      if (owner != HubStore.profileId) return;
      for (final p in only ?? todayPick()) {
        if (owner != HubStore.profileId) return;
        if (ai.containsKey(p.key)) continue;
        String b64;
        String mime = 'image/jpeg';
        if (p.asset != null) {
          final d = await rootBundle.load(p.asset!);
          b64 = base64Encode(d.buffer.asUint8List());
          if (p.asset!.endsWith('.png')) mime = 'image/png';
        } else {
          b64 = p.b64!;
        }
        final r = await AiHelper.memoryLine(b64, mime: mime);
        if (owner != HubStore.profileId || r == null) break; // 連不上就先停，下次再試
        ai[p.key] = r;
        await sp.setString(cacheKey, jsonEncode(ai));
        onEach?.call();
      }
    } catch (_) {
    } finally {
      _preparing.remove(owner);
    }
  }

  /// 玩完一個遊戲時呼叫：背景寫好今天的開場白和今天要播的照片旁白
  static Future<void> prepareToday() async {
    final owner = HubStore.profileId;
    await AiHelper.load();
    if (owner == null || owner != HubStore.profileId || AiHelper.key.isEmpty) return;
    final date = HubStore.today();
    final cacheKey = _openKey;
    final r = await AiHelper.shortOpening(todayFacts().join('\n'));
    if (owner != HubStore.profileId || date != HubStore.today()) return;
    if (r != null) {
      openingDate = date;
      opening = r;
      try {
        final sp = await SharedPreferences.getInstance();
        await sp.setString(cacheKey, jsonEncode({'date': date, 'text': r}));
      } catch (_) {}
    }
    if (owner == HubStore.profileId) await prepare();
    if (owner == HubStore.profileId) prefetchTodaySpeech();
  }

  static const names = {'store': '巷口柑仔店', 'number': '數字記憶', 'mole': '記憶打地鼠', 'tea': '泡茶', 'puzzle': '懷舊拼圖', 'breath': '吐氣練習', 'balloon': '吹氣熱氣球'};

  static List<Map<String, dynamic>> todayPlays() {
    final now = DateTime.now();
    return HubStore.log.where((e) {
      final t = DateTime.tryParse(e['time'] ?? '');
      return t != null && t.year == now.year && t.month == now.month && t.day == now.day && names.containsKey(e['game']);
    }).toList();
  }

  /// 給 AI 的今天紀錄：只有遊戲名稱和進步退步，沒有名字和照片
  static List<String> todayFacts() {
    final games = todayPlays().map((e) => e['game'] as String).toSet();
    return [
      '今天練習了 ${todayPlays().length} 個遊戲：${games.map((k) => names[k]).join('、')}',
      for (final k in games) '${names[k]}：${HubStore.trend(k) > 0 ? '比上次進步' : (HubStore.trend(k) < 0 ? '比上次吃力一點' : '跟上次差不多')}',
      '這週已經練習 ${HubStore.weekCount()} 天（目標 3 天）',
    ];
  }

  /// 不用 AI 的開場白
  static String ruleOpening() {
    final plays = todayPlays();
    final up = plays.map((e) => e['game'] as String).toSet().where((k) => HubStore.trend(k) > 0).map((k) => names[k]).toList();
    final n = plays.length;
    if (n == 0) return '謝謝您今天來練習，送您一段回憶。';
    if (up.isNotEmpty) return '今天練了 $n 個遊戲，${up.first}還比上次進步了！送您一段回憶。';
    return '今天練了 $n 個遊戲，辛苦了！送您一段回憶。';
  }

  static bool get aiOpeningToday => openingDate == HubStore.today() && opening != null;

  /// 練習完、AI 寫好今天的開場白和旁白後，順便請 Gemini 唸好（存在記憶體，等一下看短片直接播）
  static void prefetchTodaySpeech() {
    if (aiOpeningToday) Feel.prefetch(opening!);
    for (final p in todayPick()) {
      final a = ai[p.key];
      if (a != null && !voices.containsKey(p.key)) Feel.prefetch('${a['line']} ${a['ask']}');
    }
  }

  static String todayOpening() => (openingDate == HubStore.today() && opening != null) ? opening! : ruleOpening();

  // ===== 給家人頁看的觀看紀錄 =====
  static List<Map<String, dynamic>> views() => HubStore.log.where((e) => e['game'] == 'short').toList();

  /// 看過短片的日子中，隔天有回來練習的比例（只算已經過了隔天的）
  static (int, int) nextDayReturn() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final days = <DateTime>{};
    for (final e in views()) {
      final t = DateTime.tryParse(e['time'] ?? '');
      if (t != null) days.add(DateTime(t.year, t.month, t.day));
    }
    int back = 0, total = 0;
    for (final d in days) {
      final next = d.add(const Duration(days: 1));
      if (!next.isBefore(today)) continue; // 隔天還沒過完，先不算
      total++;
      if (HubStore.stamps.contains('${next.year}-${next.month}-${next.day}')) back++;
    }
    return (back, total);
  }
}

/// 短片裡的一幕：開場、照片、結尾
class _Scene {
  final String kind; // open / photo / end
  final ShortPhoto? photo;
  final String title;
  final String text; // 字幕（照片：旁白）
  final String ask; // 照片：聊天問題
  final String? face;
  final Map<String, String>? voice; // 家人錄音
  final bool ai; // 旁白／開場白是 AI 寫的（用 Gemini 真人語音唸，不套內建錄音）
  _Scene(this.kind, {this.photo, this.title = '', this.text = '', this.ask = '', this.face, this.voice, this.ai = false});

  /// 這一幕要唸的話（有家人錄音時只唸聊天問題）
  String get spoken => voice != null ? ask : (kind == 'photo' ? '$text $ask' : text);
}

/// 回憶短片（全畫面、自動播放）
class MemoryShort extends StatefulWidget {
  final MyStoreGame game;
  const MemoryShort({super.key, required this.game});
  @override
  State<MemoryShort> createState() => _MemoryShortState();
}

class _MemoryShortState extends State<MemoryShort> with SingleTickerProviderStateMixin {
  bool loaded = false;
  List<ShortPhoto> pics = [];
  List<_Scene> scenes = [];
  int i = 0;
  int furthest = 0;
  bool paused = false;
  int pauses = 0, replays = 0;
  late final AnimationController clock = AnimationController(vsync: this);
  Duration? voiceLen; // 這一幕家人錄音的長度

  bool get _sound => widget.game.isSoundOn;
  bool get _atEnd => i == scenes.length - 1;
  bool get _finished => _atEnd && clock.isCompleted;

  @override
  void initState() {
    super.initState();
    clock.addListener(() => setState(() {}));
    clock.addStatusListener((st) {
      if (st == AnimationStatus.completed && !_atEnd) _show(i + 1);
    });
    _init();
  }

  Future<void> _init() async {
    // 載入不能卡住：讀紀錄逾時／出錯就用示範照片照樣播；
    // 先載照片只是為了不閃爍，逾時或解碼失敗也不能讓畫面停在黑屏。
    try {
      await MemoryStore.load().timeout(const Duration(seconds: 3), onTimeout: () {});
    } catch (_) {}
    if (!mounted) return;
    try {
      pics = MemoryStore.todayPick();
    } catch (_) {
      pics = MemoryStore.demo;
    }
    // 壞掉的照片資料直接跳過，不要讓解碼錯誤把整個短片弄掛
    pics = pics.where((p) {
      if (p.asset != null) return true;
      try {
        return p.bytes != null && p.bytes!.isNotEmpty;
      } catch (_) {
        return false;
      }
    }).toList();
    if (pics.isEmpty) pics = MemoryStore.demo;
    final open = MemoryStore.todayOpening();
    final end = _ending;
    scenes = [
      _Scene('open', title: '${(HubStore.profileName ?? '').trim().isEmpty ? '' : '${HubStore.profileName!.trim()}，'}今天辛苦了！', text: open, ai: MemoryStore.aiOpeningToday),
      for (final p in pics)
        () {
          final a = MemoryStore.ai[p.key];
          return _Scene('photo', photo: p, text: a?['line'] ?? p.line, ask: a?['ask'] ?? p.ask, voice: MemoryStore.voices[p.key], ai: a != null);
        }(),
      _Scene('end', title: end.$1, text: end.$2, face: end.$3, ask: '跟家人聊聊：今天哪一張照片最有感覺？'),
    ];
    // AI 寫的旁白：開場那一幕播放時，在背景先請 Gemini 唸好（通常在練習完就已經唸好了）
    for (final sc in scenes) {
      if (sc.ai) Feel.prefetch(sc.spoken);
    }
    // 先把照片載好，照片出場時才不會先出現一個空白框（平行載、最多等約 1.5 秒）
    try {
      await Future.wait([
        for (final p in pics)
          precacheImage(p.asset != null ? artImageProvider(p.asset!) : MemoryImage(p.bytes!), context)
              .timeout(const Duration(milliseconds: 1500), onTimeout: () {})
              .catchError((_) {}),
      ]).timeout(const Duration(seconds: 2), onTimeout: () => []);
    } catch (_) {}
    if (!mounted) return;
    setState(() => loaded = true);
    if (_sound) Voice.startMusic(volume: .2);
    _show(0);
  }

  (String, String, String) get _ending {
    final n = HubStore.lettersUnlocked;
    if (n == 0) return ('明天見！', '明天練習完，還有新的回憶喔！', HubStore.companionAsset(1));
    final l = HubStore.letters[n - 1];
    return (l[0], l[1], l[2]);
  }

  /// 一幕要播多久：照字數估唸完的時間（中文約每字 0.3 秒），有家人錄音就照錄音長度
  Duration _lengthOf(_Scene sc) {
    double sec;
    if (sc.voice != null) {
      sec = (voiceLen?.inMilliseconds ?? 12000) / 1000 + sc.ask.length * .3 + 3;
    } else {
      sec = (sc.text.length + sc.ask.length) * .3 + 3.5;
    }
    if (sc.kind == 'open') sec += _todayGames.length * .45 + 1.5; // 今天的成績一個一個跳出來
    if (sc.kind == 'end') sec += 4.5; // 拆信封＋下集預告
    if (sc.kind == 'photo') sec += 1.2; // 照片掉下來
    return Duration(milliseconds: (sec.clamp(8, 30) * 1000).round());
  }

  Future<void> _show(int to) async {
    Feel.quiet();
    Voice.stop();
    final sc = scenes[to];
    setState(() {
      i = to;
      paused = false;
      if (i > furthest) furthest = i;
      voiceLen = null;
    });
    clock.duration = _lengthOf(sc);
    clock.forward(from: 0);
    if (sc.voice != null && _sound) {
      // 家人的聲音：音樂調小，放錄音；錄音放完再唸聊天問題
      Voice.musicVolume(.06);
      voiceLen = await Voice.play(sc.voice!).timeout(const Duration(seconds: 5), onTimeout: () => null);
      if (!mounted || i != to) return;
      final wait = voiceLen ?? const Duration(seconds: 12);
      Future.delayed(wait + const Duration(milliseconds: 600), () {
        if (!mounted || i != to || paused) return;
        Voice.musicVolume(.2);
        Feel.sayAlways(widget.game, sc.ask, ai: sc.ai);
      });
    } else if (_sound) {
      Voice.musicVolume(.2);
      // 短片的旁白本來就是內容，只要「聲音」開著就唸（不看「唸題目」的設定）
      Feel.sayAlways(widget.game, sc.spoken, ai: sc.ai);
    }
  }

  /// 點畫面任何地方：直接跳下一頁，不用等旁白唸完（50–65 歲使用者可能想快一點）。
  /// 最後一頁就直接播完，出現「再看一次／回首頁」。暫停中點畫面也一樣往下。
  void _skip() {
    if (!loaded || scenes.isEmpty) return;
    if (!_atEnd) {
      if (paused && _sound) Voice.resumeMusic();
      _show(i + 1);
    } else if (!clock.isCompleted) {
      Feel.quiet();
      clock.value = 1;
      setState(() => paused = false);
    }
  }

  void _pause() {
    clock.stop();
    Feel.quiet();
    Voice.stop();
    Voice.pauseMusic();
    setState(() {
      paused = true;
      pauses++;
    });
  }

  void _resume() {
    if (_sound) Voice.resumeMusic();
    _show(i); // 從這一幕重新播（唸到一半的話沒辦法接著唸）
  }

  void _replay() {
    replays++;
    if (_sound) Voice.resumeMusic();
    _show(0);
  }

  void close() {
    if (!loaded) {
      clock.stop();
      Feel.quiet();
      Voice.stop();
      Voice.stopMusic();
      widget.game.overlays.remove('MemoryShort');
      return;
    }
    // 研究用：看到第幾幕、有沒有看完、有幾張是 AI 寫的、有幾張是家人的聲音、暫停幾次
    HubStore.log.add({
      'time': DateTime.now().toIso8601String(),
      'game': 'short',
      'seen': furthest + 1,
      'total': scenes.length,
      'done': furthest >= scenes.length - 1,
      'aiLines': pics.where((p) => MemoryStore.ai.containsKey(p.key)).length,
      'aiOpening': MemoryStore.openingDate == HubStore.today() && MemoryStore.opening != null,
      'voices': pics.where((p) => MemoryStore.voices.containsKey(p.key)).length,
      'pauses': pauses,
      'replays': replays,
      'demo': pics.any((p) => p.asset != null),
    });
    HubStore.save();
    clock.stop();
    Feel.quiet();
    Voice.stop();
    Voice.stopMusic();
    widget.game.overlays.remove('MemoryShort');
  }

  @override
  void dispose() {
    clock.dispose();
    Feel.quiet();
    Voice.stop();
    Voice.stopMusic();
    super.dispose();
  }


  // ===================== 畫面 =====================
  // 一支短片三段：
  // 1. 開場：孫子跑進柑仔店前，報今天練了什麼（照實際紀錄，一個一個跳出來）
  // 2. 照片：像拍立得掉到木桌上，每張鏡頭動法不一樣（推近／橫移／拉遠），播完滑到旁邊那疊
  // 3. 結尾：信封打開、信紙抽出來（孫子的信），最後出現「下集預告」
  // 全部用畫的，不用 AI 改照片、不合成人臉。

  static const _short = {'store': '菜', 'number': '數', 'mole': '鼠', 'tea': '茶', 'puzzle': '拼', 'breath': '球', 'balloon': '氣'};

  double _bob(double sec, {double amp = 6, double speed = 3}) => math.sin(sec * speed) * amp;

  /// 字幕一個字一個字出來（大約跟唸的速度一樣）
  String _typed(String s, double sec) => s.substring(0, (sec / .22).floor().clamp(0, s.length));

  /// 先用透明字排好位置，字一個一個出來時版面才不會跳
  Widget _typing(String text, double sec, TextStyle style) => Stack(children: [
        Text(text, style: style.copyWith(color: Colors.transparent)),
        Text(_typed(text, sec.clamp(0, 99).toDouble()), style: style),
      ]);

  List<String> get _todayGames => MemoryStore.todayPlays().map((e) => e['game'] as String).toSet().toList();

  // ---------- 1. 開場 ----------
  Widget _chip(String k, double p) {
    final g = widget.game;
    if (p <= 0) return const SizedBox(width: 0, height: 0);
    final up = HubStore.trend(k) > 0;
    return Transform.scale(
      scale: Curves.elasticOut.transform(p.clamp(0, 1).toDouble()),
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 8, 18, 8),
        decoration: BoxDecoration(
          color: C.card,
          borderRadius: BorderRadius.circular(40),
          border: Border.all(color: C.border, width: 3),
          boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 8, offset: Offset(0, 4))],
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Container(
            width: 52,
            height: 52,
            alignment: Alignment.center,
            decoration: BoxDecoration(shape: BoxShape.circle, color: C.warnBg, border: Border.all(color: C.border, width: 2)),
            child: Text(_short[k] ?? '', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900, color: C.border, fontFamily: 'Noto Sans TC')),
          ),
          const SizedBox(width: 10),
          Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(MemoryStore.names[k] ?? '', style: ts(g, 24, w: FontWeight.w900)),
            Text(up ? '比上次進步了！' : '完成了 ✓', style: ts(g, 18, w: FontWeight.w800, color: up ? C.good : C.muted)),
          ]),
        ]),
      ),
    );
  }

  Widget _openScene(_Scene sc, double sec, double t) {
    final g = widget.game;
    final enter = Curves.easeOutCubic.transform((sec / .9).clamp(0, 1));
    final boyIn = Curves.easeOutBack.transform(((sec - .2) / 1.0).clamp(0, 1));
    final games = _todayGames;
    final chipsAt = .9 + sc.text.length * .22;
    return Stack(children: [
      // 柑仔店前的巷子，鏡頭慢慢橫移
      Positioned.fill(
        child: ClipRect(
          child: Transform.scale(
            scale: 1.1 + .05 * t,
            alignment: Alignment(-.6 + 1.2 * t, 0),
            child: avatarImage('lib/assets/images/photo_alley.jpg', fit: BoxFit.cover),
          ),
        ),
      ),
      Positioned.fill(child: Container(color: const Color(0xFF3A2414).withValues(alpha: .38))),
      // 孫子從右邊跑進來，說話時輕輕晃
      Positioned(
        right: 30 - 340 * (1 - boyIn),
        bottom: 60 + _bob(sec),
        child: avatarImage(HubStore.companionAsset(1), height: 390),
      ),
      Positioned(
        left: 46,
        top: 44,
        width: 560,
        child: Opacity(
          opacity: enter,
          child: Transform.translate(
            offset: Offset(0, 24 * (1 - enter)),
            child: Panel(
              padding: const EdgeInsets.fromLTRB(26, 16, 26, 20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 230),
                child: SingleChildScrollView(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text(sc.title, style: ts(g, 30, w: FontWeight.w900, serif: true, color: C.accent)),
                    const SizedBox(height: 8),
                    _typing(sc.text, sec - .6, ts(g, 28, w: FontWeight.w700).copyWith(height: 1.5)),
                  ]),
                ),
              ),
            ),
          ),
        ),
      ),
      // 今天的成績：照實際紀錄一個一個跳出來
      if (games.isNotEmpty)
        Positioned(
          left: 46,
          top: 330,
          bottom: 96,
          width: 600,
          child: SingleChildScrollView(
            child: Wrap(spacing: 12, runSpacing: 12, children: [
              for (int k = 0; k < games.length; k++) _chip(games[k], (sec - chipsAt - k * .45) / .6),
            ]),
          ),
        ),
    ]);
  }

  // ---------- 2. 照片 ----------
  /// 拍立得：白框、下面留白寫字、上面貼一段紙膠帶；照片裡的鏡頭每張動法不同
  Widget _polaroid(ShortPhoto p, {required int idx, required double t, required double develop, double shadow = 24}) {
    final g = widget.game;
    final tt = Curves.easeInOut.transform(t.clamp(0, 1).toDouble());
    final (double scale, Alignment align) = switch (idx % 3) {
      0 => (1.0 + .18 * tt, const Alignment(-.5, -.4)), // 慢慢推近
      1 => (1.22, Alignment(-1 + 2 * tt, 0)), // 從左橫移到右
      _ => (1.32 - .32 * tt, const Alignment(.3, .2)), // 從特寫拉遠
    };
    return SizedBox(
      width: 600,
      height: 384,
      child: Stack(clipBehavior: Clip.none, children: [
        Positioned.fill(
          child: Container(
            decoration: BoxDecoration(
              color: const Color(0xFFFBF6EA),
              borderRadius: BorderRadius.circular(4),
              boxShadow: [BoxShadow(color: Colors.black54, blurRadius: shadow, offset: Offset(0, shadow / 3))],
            ),
          ),
        ),
        Positioned(
          left: 14,
          right: 14,
          top: 14,
          bottom: 50,
          child: ClipRect(
            child: ColorFiltered(
              colorFilter: ColorFilter.matrix(developMatrix(develop)),
              child: Transform.scale(scale: scale, alignment: align, child: SizedBox.expand(child: p.image())),
            ),
          ),
        ),
        Positioned(
          left: 22,
          bottom: 10,
          child: Text('回憶 ${idx + 1}／${pics.length}', style: ts(g, 22, w: FontWeight.w700, serif: true, color: C.muted)),
        ),
        // 紙膠帶
        Positioned(
          top: -12,
          left: 245,
          child: Transform.rotate(
            angle: idx.isEven ? -.06 : .05,
            child: Container(width: 110, height: 28, color: (idx.isEven ? C.gold : const Color(0xFF9CC3A4)).withValues(alpha: .6)),
          ),
        ),
      ]),
    );
  }

  /// 放在桌上那疊的位置（播完的照片會滑過去）
  (double, double) _pilePose(int k) => (k.isOdd ? -80.0 : 80.0, k.isOdd ? -.08 : .07);

  Widget _photoScene(_Scene sc, double sec, double t) {
    final g = widget.game;
    final idx = i - 1;
    final fall = (sec / 1.1).clamp(0.0, 1.0);
    final land = Curves.easeOutBack.transform(fall);
    final leave = Curves.easeInCubic.transform(((t - .94) / .06).clamp(0, 1));
    final rest = idx.isEven ? -.025 : .03;
    final (pileDx, pileAngle) = _pilePose(idx);
    final angle = rest + (1 - land) * (idx.isEven ? -.35 : .35) + leave * (pileAngle - rest);
    final dy = -540 * (1 - land) + leave * 10;
    final dx = leave * pileDx;
    final develop = Curves.easeInOut.transform(((sec - .8) / .8).clamp(0, 1));

    final hasVoice = sc.voice != null;
    final lineSec = hasVoice ? 0.0 : sec - 1.0;
    final askAt = hasVoice ? ((voiceLen?.inMilliseconds ?? 12000) / 1000 + .6) : sc.text.length * .22 + 1.3;
    final subIn = Curves.easeOutCubic.transform(((sec - .6) / .6).clamp(0, 1));

    return Stack(children: [
      Positioned.fill(child: CustomPaint(painter: _TablePainter())),
      // 之前的照片疊在旁邊
      for (int k = math.max(0, idx - 2); k < idx; k++)
        Positioned(
          left: 200 + _pilePose(k).$1,
          top: 30,
          child: Opacity(opacity: .75, child: Transform.rotate(angle: _pilePose(k).$2, child: _polaroid(pics[k], idx: k, t: 1, develop: 1, shadow: 10))),
        ),
      // 這一張：掉下來、彈一下、落在桌上
      Positioned(
        left: 200 + dx,
        top: 26 + dy,
        child: Transform.rotate(
          angle: angle,
          child: Transform.scale(scale: 1 + .15 * (1 - Curves.easeOut.transform(fall)), child: _polaroid(sc.photo!, idx: idx, t: t, develop: develop, shadow: 6 + 20 * land)),
        ),
      ),
      // 字幕：孫子的頭像跟著輕輕晃，像在講話
      Positioned(
        left: 24,
        right: 24,
        top: 412,
        height: 134,
        child: Opacity(
          opacity: subIn,
          child: Row(children: [
            Transform.translate(offset: Offset(0, _bob(sec, amp: 4, speed: 5)), child: avatarImage(HubStore.companionAsset(1), height: 120)),
            const SizedBox(width: 8),
            Expanded(
              child: Panel(
                padding: const EdgeInsets.fromLTRB(22, 8, 22, 8),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: SizedBox(
                    width: 780,
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                      if (hasVoice)
                        Row(children: [
                          const Icon(Icons.graphic_eq_rounded, color: C.accent, size: 30),
                          const SizedBox(width: 8),
                          Text('家人錄給您的話', style: ts(g, 26, w: FontWeight.w800, color: C.accent)),
                        ])
                      else
                        _typing(sc.text, lineSec, ts(g, 26, w: FontWeight.w700)),
                      const SizedBox(height: 2),
                      Opacity(opacity: (sec - askAt).clamp(0, 1).toDouble(), child: Text('想一想：${sc.ask}', style: ts(g, 24, w: FontWeight.w800, color: C.good))),
                    ]),
                  ),
                ),
              ),
            ),
          ]),
        ),
      ),
    ]);
  }

  // ---------- 3. 結尾：孫子的信＋下集預告 ----------
  Widget _endScene(_Scene sc, double sec) {
    final g = widget.game;
    final envIn = Curves.easeOutCubic.transform((sec / .8).clamp(0, 1));
    final flap = Curves.easeInOut.transform(((sec - .8) / .6).clamp(0, 1)); // 0 蓋著 → 1 打開
    final rise = Curves.easeOutCubic.transform(((sec - 1.3) / .9).clamp(0, 1)); // 信紙抽出來
    final n = HubStore.lettersUnlocked;
    final next = n < HubStore.letters.length ? HubStore.letters[n][0] : null;
    final teaserAt = 2.3 + sc.text.length * .22 + .8;
    final teaser = ((sec - teaserAt) / .6).clamp(0.0, 1.0);
    const envW = 540.0, envH = 250.0, envLeft = 230.0;
    final envTop = 300 + 330 * (1 - envIn);
    final paperTop = envTop + 40 - (envTop + 40 - 26) * rise;

    Widget flapW() => Positioned(
          left: envLeft,
          top: envTop,
          child: Transform(
            alignment: Alignment.topCenter,
            transform: Matrix4.identity()
              ..setEntry(3, 2, .0015)
              ..rotateX(math.pi * flap),
            child: CustomPaint(size: const Size(envW, envH * .55), painter: _FlapPainter()),
          ),
        );

    return Stack(children: [
      Positioned.fill(child: CustomPaint(painter: _TablePainter())),
      // 信封背面
      Positioned(
        left: envLeft,
        top: envTop,
        child: Container(width: envW, height: envH, decoration: BoxDecoration(color: const Color(0xFFC9A97A), borderRadius: BorderRadius.circular(8), boxShadow: const [BoxShadow(color: Colors.black45, blurRadius: 16, offset: Offset(0, 8))])),
      ),
      if (flap >= .5) flapW(),
      // 信紙
      if (rise > 0)
        Positioned(
          left: envLeft + 20,
          top: paperTop,
          width: envW - 40,
          height: 290,
          child: Container(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 14),
            decoration: BoxDecoration(color: const Color(0xFFFFFBF0), borderRadius: BorderRadius.circular(6), border: Border.all(color: const Color(0xFFE2D3B5), width: 2)),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: 452,
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                  Text(sc.title, style: ts(g, 26, w: FontWeight.w900, serif: true, color: C.accent)),
                  const SizedBox(height: 8),
                  _typing(sc.text, sec - 2.3, ts(g, 24, w: FontWeight.w600).copyWith(height: 1.55)),
                  const SizedBox(height: 6),
                  Opacity(opacity: (sec - teaserAt + .4).clamp(0, 1).toDouble(), child: Text(sc.ask, style: ts(g, 20, w: FontWeight.w800, color: C.good))),
                ]),
              ),
            ),
          ),
        ),
      // 信封前面的口袋（信紙從這裡抽出來）
      Positioned(left: envLeft, top: envTop, child: CustomPaint(size: const Size(envW, envH), painter: _PocketPainter())),
      if (flap < .5) flapW(),
      // 寫信的人
      Positioned(
        right: 24,
        bottom: 110 + _bob(sec),
        child: Opacity(opacity: rise, child: avatarImage(sc.face ?? HubStore.companionAsset(1), height: 230)),
      ),
      // 下集預告
      Positioned(
        left: 30 - 60 * (1 - teaser),
        bottom: 26,
        width: 540,
        child: Opacity(
          opacity: teaser,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
            decoration: BoxDecoration(color: const Color(0xFF2E2017).withValues(alpha: .85), borderRadius: BorderRadius.circular(16), border: Border.all(color: C.gold, width: 2)),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(next != null ? '下集預告：$next' : '明天練習完，還有新的回憶', maxLines: 1, style: ts(g, 24, w: FontWeight.w900, color: C.gold)),
            ),
          ),
        ),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.game;
    if (!loaded) {
      // 按下「看回憶短片」立刻有反應：顯示準備中＋可以先回首頁，不會黑屏沒反應
      return Scene(
        bg: null,
        veil: 0,
        child: Stack(children: [
          Positioned.fill(child: Container(color: const Color(0xFF2E2017))),
          Center(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              const Companion(height: 150),
              const SizedBox(height: 14),
              Text('回憶故事準備中…', style: ts(g, 34, w: FontWeight.w900, serif: true, color: C.card)),
              const SizedBox(height: 10),
              Text('馬上就好，請等一下下', style: ts(g, 24, color: C.card)),
              const SizedBox(height: 20),
              const CircularProgressIndicator(color: C.gold),
              const SizedBox(height: 26),
              BigBtn(g, '回首頁', width: 220, height: 66, size: 26, onTap: close),
            ]),
          ),
        ]),
      );
    }
    final sc = scenes[i];
    final t = clock.value;
    final sec = t * (clock.duration?.inMilliseconds ?? 0) / 1000;
    final Widget body = switch (sc.kind) {
      'open' => _openScene(sc, sec, t),
      'photo' => _photoScene(sc, sec, t),
      _ => _endScene(sc, sec),
    };

    return Container(
      color: Colors.black.withValues(alpha: .6),
      child: Scene(
        bg: null,
        veil: 0,
        child: Stack(children: [
          // 點畫面任何地方就跳下一頁（按鈕疊在上面，照常可按）
          Positioned.fill(child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: _skip, child: ClipRect(child: body))),
          // 四周暗角，像在看電影
          const Positioned.fill(
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(gradient: RadialGradient(radius: 1.1, colors: [Colors.transparent, Color(0x88000000)], stops: [.62, 1])),
              ),
            ),
          ),
          // 上面的進度條：每一幕一段，播到哪裡就填到哪裡
          Positioned(
            left: 40,
            right: 40,
            top: 8,
            height: 8,
            child: Row(children: [
              for (int k = 0; k < scenes.length; k++)
                Expanded(
                  child: Container(
                    margin: const EdgeInsets.symmetric(horizontal: 3),
                    decoration: BoxDecoration(color: C.card.withValues(alpha: .25), borderRadius: BorderRadius.circular(4)),
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(widthFactor: k < i ? 1 : (k == i ? t : 0), child: Container(decoration: BoxDecoration(color: C.gold, borderRadius: BorderRadius.circular(4)))),
                  ),
                ),
            ]),
          ),
          // 提示放在按鈕左邊的木頭桌面上；放左上角會被照片蓋住
          if (!_finished && !paused)
            Positioned(right: 360, bottom: 36, child: IgnorePointer(child: Text('點畫面可以跳下一頁', style: ts(g, 22, w: FontWeight.w700, color: C.card)))),
          if (paused)
            Positioned(left: 40, top: 26, child: Text('暫停中，按「繼續」會從這一段重新播，點畫面跳下一頁', style: ts(g, 22, w: FontWeight.w700, color: C.card))),
          Positioned(
            right: 32,
            bottom: 20,
            child: Row(children: [
              if (_finished) ...[
                BigBtn(g, '再看一次', quiet: true, width: 190, height: 62, size: 24, onTap: _replay),
                const SizedBox(width: 12),
                BigBtn(g, '回首頁', primary: true, width: 200, height: 62, size: 26, onTap: close),
              ] else ...[
                paused
                    ? BigBtn(g, '繼續 ▶', primary: true, width: 190, height: 62, size: 26, onTap: _resume)
                    : BigBtn(g, '暫停', width: 160, height: 62, size: 26, onTap: _pause),
                const SizedBox(width: 12),
                BigBtn(g, '回首頁', quiet: true, width: 150, height: 62, size: 24, onTap: close),
              ],
            ]),
          ),
        ]),
      ),
    );
  }
}

/// 木頭桌面：木板縫、木紋、上方一盞燈
class _TablePainter extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final r = Offset.zero & s;
    c.drawRect(r, Paint()..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xFF7A5234), Color(0xFF553620)]).createShader(r));
    final seam = Paint()
      ..color = const Color(0x40000000)
      ..strokeWidth = 3;
    for (double y = 80; y < s.height; y += 110) {
      c.drawLine(Offset(0, y), Offset(s.width, y), seam);
    }
    final grain = Paint()
      ..color = const Color(0x16FFFFFF)
      ..strokeWidth = 1.4
      ..style = PaintingStyle.stroke;
    for (int k = 0; k < 46; k++) {
      final y0 = (k * 41 % s.height.toInt()).toDouble() + (k % 5) * 3;
      final path = Path()..moveTo(0, y0);
      for (double x = 0; x <= s.width; x += 40) {
        path.lineTo(x, y0 + math.sin(x / 110 + k) * 5);
      }
      c.drawPath(path, grain);
    }
    c.drawRect(r, Paint()..shader = const RadialGradient(center: Alignment(0, -.45), radius: .85, colors: [Color(0x55FFE2B0), Color(0x00000000)]).createShader(r));
  }

  @override
  bool shouldRepaint(covariant CustomPainter o) => false;
}

/// 信封蓋子（三角形）
class _FlapPainter extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final p = Path()
      ..moveTo(0, 0)
      ..lineTo(s.width, 0)
      ..lineTo(s.width / 2, s.height)
      ..close();
    c.drawPath(p, Paint()..color = const Color(0xFFD7B988));
    c.drawPath(p, Paint()
      ..color = const Color(0xFFA9875A)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2);
    c.drawCircle(Offset(s.width / 2, s.height * .78), 16, Paint()..color = const Color(0xFFB8432F)); // 封蠟
  }

  @override
  bool shouldRepaint(covariant CustomPainter o) => false;
}

/// 信封前面的口袋（V 字形）
class _PocketPainter extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final p = Path()
      ..moveTo(0, s.height * .32)
      ..lineTo(s.width / 2, s.height * .72)
      ..lineTo(s.width, s.height * .32)
      ..lineTo(s.width, s.height)
      ..lineTo(0, s.height)
      ..close();
    c.drawPath(p, Paint()..color = const Color(0xFFE6CD9F));
    c.drawPath(p, Paint()
      ..color = const Color(0xFFA9875A)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2);
  }

  @override
  bool shouldRepaint(covariant CustomPainter o) => false;
}
