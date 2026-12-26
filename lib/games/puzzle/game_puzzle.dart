// 【負責人：陳韋如】
// 新增：懷舊拼圖（老師提出：照片拆成拼圖，拼完才能看下一張；拼完照片會「動起來」當獎勵）
// DEMO 先用內建照片；正式版可改成長者自己手機裡常看的照片，並接 AI 把照片做成動態故事。
// 12/2 改（張芷瑜，經陳韋如同意）：
// 1. 拼完的獎勵改用回憶短片的效果：照片從黃黑色慢慢「顯影」成彩色、故事一個字一個字出來並唸出來；
//    這張照片有家人錄音（家人頁 → 回憶短片的照片 → 錄一段話）就放家人的聲音（N20）。
// 2. 懷舊問答從「考試」變「聊天」：選項保留（不想說話時好按），多一個「我想說給家人聽」，
//    錄下長者自己說的話，存在這支手機，家人頁可以聽（B05–B07 懷舊在於聊回憶；N16–N18 社交動機）。
import 'dart:async';
import 'package:mystore/core/avatar_images.dart';
import 'dart:ui' as ui;
import 'package:flutter/services.dart' show rootBundle;
import 'dart:math';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mystore/core/device_input.dart';
import 'package:mystore/core/ai.dart';
import 'package:flutter/material.dart';
import 'package:mystore/main_game.dart';
import 'package:mystore/home/hub_menu.dart';
import 'package:mystore/core/hub_store.dart';
import 'package:mystore/core/ui.dart';
import 'package:mystore/core/feel.dart';
import 'package:mystore/core/voice.dart';
import 'package:mystore/home/memory_short.dart';

class _Photo {
  final String src, name, q1, q2;
  final List<String> a1, a2;
  final String story;
  final Uint8List? bytes; // 新增：長者自己匯入的照片
  const _Photo(this.src, this.name, this.q1, this.a1, this.q2, this.a2, this.story, [this.bytes]);
}

// 新增：照片顯示（內建圖或匯入的照片都用這個）
Widget _img(_Photo p, {double? width, double? height}) => p.bytes != null
    ? Image.memory(p.bytes!, width: width, height: height, fit: BoxFit.cover)
    : avatarImage(p.src, width: width, height: height, fit: BoxFit.cover);

_Photo _userPhoto(Uint8List b, int i) => _Photo('', '這張照片', '這張照片是在哪裡拍的？', ['家裡', '出去玩', '工作的地方', '想不起來也沒關係'],
    '照片裡有誰？', ['家人', '朋友', '我自己', '其他人'], '看著這張照片，好像又回到了那一天……', b);

// 保留瀏覽時間供分析，照片由使用者明確選擇。

final _defaultPhotos = <_Photo>[
  _Photo('lib/assets/images/background_0.jpg', '巷口柑仔店', '這是哪裡呢？', ['柑仔店', '菜市場', '廟口'], '小時候在柑仔店最常買什麼？', ['糖果', '汽水', '餅乾', '想不起來也沒關係'],
      '放學的鐘聲響了，孩子們一路跑到巷口的柑仔店，玻璃罐裡的糖果亮晶晶的……'),
  _Photo('lib/assets/images/dish_tomato_egg.png', '番茄炒蛋', '這是什麼菜？', ['番茄炒蛋', '蔥花蛋', '炒高麗菜'], '以前家裡誰最會煮這道菜？', ['媽媽', '家人', '我自己', '其他人'],
      '鍋子一熱，雞蛋滑進去「滋」的一聲，番茄的香味飄滿整間廚房……'),
  _Photo('lib/assets/images/icon_table.png', '泡茶桌', '這是什麼時候會用到的？', ['泡茶聊天', '吃飯', '拜拜'], '以前常跟誰一起泡茶？', ['家人', '鄰居', '朋友', '自己喝'],
      '午後的客廳，茶壺冒著白煙，大家坐在小圓桌旁邊，聊著今天巷口的新鮮事……'),
  _Photo('lib/assets/images/photo_alley.jpg', '老巷弄', '這是哪裡呢？', ['巷子口', '菜市場', '學校'], '小時候常在巷子裡玩什麼？', ['跳房子', '捉迷藏', '騎腳踏車', '其他'],
      '傍晚的巷子裡，鄰居搬出板凳乘涼，孩子們跑來跑去，媽媽在門口喊回家吃飯……'),
  _Photo('lib/assets/images/photo_home.jpg', '鄰居家', '這是誰的家？', ['鄰居家', '親戚家', '自己家'], '以前跟鄰居常一起做什麼？', ['泡茶聊天', '一起煮飯', '互相幫忙', '其他'],
      '隔壁的門總是開著，走進去就有人招呼「呷飽未？」……'),
  _Photo('lib/assets/images/photo_home.jpg', '我的家', '這是家裡的哪裡？', ['客廳', '廚房', '房間'], '家裡最常聚在一起的時候是？', ['吃飯', '過年', '看電視', '其他'],
      '一家人圍在客廳，電視開著，桌上擺著水果，大家有說有笑……'),
];
List<_Photo> _photos = _defaultPhotos;

// 每次活動完成一張照片。難度依報告的統一規則（同 core/adaptive.dart）：
// 答錯降一級、連續答對三次升一級；跨次使用從本機紀錄累計連對次數。
// 「答對」＝拼好且交換次數不超過格數的 2 倍（例如 3×3 不超過 18 次），否則算答錯。
class PuzzleDifficulty {
  // v4：格數 2×2（入門示範）到 5×5，對齊計畫書 3×3–5×5，2×2 保留給第一次玩。
  static int size(int level) => level.clamp(1, 4).toInt() + 1;
  static bool isOk(int n, int moves) => moves <= n * n * 2;
  static int nextLevel(int level, List<Map<String, dynamic>> prior, {required bool ok}) {
    final lv = level.clamp(1, 4).toInt();
    if (!ok) return lv > 1 ? lv - 1 : 1;
    // 從最近一筆往回數：同一級、而且也答對的連續次數
    var streak = 1;
    for (final r in prior.reversed) {
      if (r['mode'] != 'puzzle_3_levels_v1' || r['level'] != lv || r['ok'] != true) break;
      streak++;
    }
    return streak >= 3 && lv < 4 ? lv + 1 : lv;
  }
}

// Local preview estimator. Adjacent edge matching uses a 90×60 centre
// crop. A small best/runner-up distance gap means more ambiguity.
class PuzzlePreview {
  /// 歧義度：每片與其他片的左右＋上下相鄰邊距離，取最佳/次佳差距。
  /// 差距越小越難分（歧義度接近 1）。電腦估計，非長者實際難度。
  static double ambiguity(List<int> pixels, int n) {
    final w = 90 ~/ n, h = 60 ~/ n;
    double edgeGap(List<double> distances) {
      distances.sort();
      return 1 - (distances[1] - distances[0]) / (distances[1] + 1);
    }

    double sum = 0;
    for (int a = 0; a < n * n; a++) {
      final right = <double>[], bottom = <double>[];
      for (int b = 0; b < n * n; b++) {
        if (a == b) continue;
        double dRight = 0, dBottom = 0;
        for (int y = 0; y < h; y++) {
          final i = (a ~/ n * h + y) * 90 + (a % n + 1) * w - 1;
          final j = (b ~/ n * h + y) * 90 + b % n * w;
          dRight += (pixels[i] - pixels[j]).abs();
        }
        for (int x = 0; x < w; x++) {
          final i = ((a ~/ n + 1) * h - 1) * 90 + a % n * w + x;
          final j = (b ~/ n * h) * 90 + b % n * w + x;
          dBottom += (pixels[i] - pixels[j]).abs();
        }
        right.add(dRight / h);
        bottom.add(dBottom / w);
      }
      sum += (edgeGap(right) + edgeGap(bottom)) / 2;
    }
    return sum / (n * n);
  }

  /// 看起來幾乎一樣的兩塊（例如大片沙地、白牆）：平均灰階差 < [tol]。
  /// 回傳 a*100+b（雙向），拼圖判定完成時兩塊互換也算對——長者肉眼分不出來，
  /// 不該因為「看起來已經拼好」卻不結束而卡住。
  static Set<int> lookalike(List<int> pixels, int n, {double tol = 10}) {
    final w = 90 ~/ n, h = 60 ~/ n;
    final same = <int>{};
    for (int a = 0; a < n * n; a++) {
      for (int b = a + 1; b < n * n; b++) {
        double d = 0;
        for (int y = 0; y < h; y++) {
          for (int x = 0; x < w; x++) {
            d += (pixels[(a ~/ n * h + y) * 90 + a % n * w + x] - pixels[(b ~/ n * h + y) * 90 + b % n * w + x]).abs();
          }
        }
        if (d / (w * h) < tol) { same..add(a * 100 + b)..add(b * 100 + a); }
      }
    }
    return same;
  }

  static Future<List<int>> sample(Uint8List bytes) async {
    final codec=await ui.instantiateImageCodec(bytes, targetWidth: 360);
    try {
      final image=(await codec.getNextFrame()).image;
      try {
        final recorder=ui.PictureRecorder();
        final canvas=Canvas(recorder);
        final src=Size(image.width.toDouble(),image.height.toDouble());
        const dst=Size(90,60);
        final fitted=applyBoxFit(BoxFit.cover,src,dst);
        canvas.drawImageRect(image,Alignment.center.inscribe(fitted.source,Offset.zero & src),
          Offset.zero & dst,Paint()..filterQuality=FilterQuality.medium);
        final picture=recorder.endRecording();
        final small=await picture.toImage(90,60);
        picture.dispose();
        try {
          final raw=(await small.toByteData(format: ui.ImageByteFormat.rawRgba))!;
          return List.generate(5400,(i)=>
            (raw.getUint8(i*4)*.299+raw.getUint8(i*4+1)*.587+raw.getUint8(i*4+2)*.114).round());
        } finally { small.dispose(); }
      } finally { image.dispose(); }
    } finally { codec.dispose(); }
  }
}

class GamePuzzle extends StatefulWidget {
  final MyStoreGame game;
  const GamePuzzle({super.key, required this.game});
  @override
  State<GamePuzzle> createState() => _GamePuzzleState();
}

class _GamePuzzleState extends State<GamePuzzle> with SingleTickerProviderStateMixin {
  final clock = ActivityClock();
  String phase = 'loading'; // loading → source（還沒有家人的照片）/ family（家人設定）→ // browse（看照片、記停留時間）/ play / alive / q1 / q2
  int idx = 0;
  late List<int> order;
  int? sel;
  int moves = 0;
  late final DateTime start;
  final answers = <String>[];
  int playLevel = 1;
  int grid = 2;
  int goal = 0;
  bool choosing = false;
  bool aged = false; // 人工老化示範（灰階/低對比/泛黃/顆粒）
  double? ambiguityValue;
  List<int>? _pixels; // 這張照片的 90×60 灰階取樣，用來判斷長得一樣的拼塊
  Set<int> _same = {};
  final estimates = <String,double>{};
  DateTime? playStart;
  int? solvedMs;
  bool finished = false;
  late final AnimationController anim = AnimationController(vsync: this, duration: const Duration(seconds: 8))..addListener(() => setState(() {}));

  // 拼完的獎勵：這張照片有沒有家人錄音
  Map<String, String>? familyVoice;
  // 長者「說給家人聽」：錄音中、錄了幾秒、說了幾段
  bool recording = false;
  int recSec = 0;
  Timer? recTimer;
  int told = 0;
  String? recNote;

  /// 照片代號：跟回憶短片用同一套（家人錄的聲音才對得起來）
  String _keyOf(_Photo p) => p.bytes != null ? MemoryStore.keyOf(base64Encode(p.bytes!)) : p.src;

  void _startAlive() {
    familyVoice = MemoryStore.voices[_keyOf(_photos[idx])];
    if (!widget.game.isSoundOn) return;
    final ph = aiPh ?? _photos[idx];
    if (familyVoice != null) {
      Voice.play(familyVoice!);
    } else {
      Feel.sayAlways(widget.game, ph.story, ai: aiPh != null); // 拼完的故事本來就是獎勵內容，聲音開著就唸；AI 寫的用 Gemini 真人語音
    }
  }

  Future<void> startTell() async {
    Voice.stop();
    Feel.quiet();
    final ok = await Voice.startRecord();
    if (!mounted || clock.paused) {
      if (ok) await Voice.cancelRecord();
      return;
    }
    if (!ok) {
      setState(() => recNote = '沒辦法用麥克風，請家人幫忙允許，或直接點上面的答案');
      return;
    }
    setState(() {
      recording = true;
      recSec = 0;
      recNote = null;
    });
    recTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() => recSec++);
      if (recSec >= Voice.maxSec) stopTell(save: true);
    });
  }

  Future<void> stopTell({required bool save}) async {
    recTimer?.cancel();
    if (!recording) return;
    setState(() => recording = false);
    if (!save) {
      await Voice.cancelRecord();
      return;
    }
    final v = await Voice.stopRecord();
    if (!mounted) return;
    if (v == null) {
      setState(() => recNote = '好像沒有錄到，可以再說一次，或直接點上面的答案');
      return;
    }
    final ph = aiPh ?? _photos[idx];
    // 只存在這支手機；研究紀錄只記「說了幾段」，不存錄音內容
    await MemoryStore.addTold({'time': DateTime.now().toIso8601String(), 'photo': ph.name, 'q': phase == 'q1' ? ph.q1 : ph.q2, ...v});
    if (!mounted) return;
    told++;
    answers.add('說給家人聽了');
    Feel.say(widget.game, '錄好了，家人會聽到喔');
    setState(() => phase = phase == 'q1' ? 'q2' : 'check');
  }

  // 新增：記錄長者在每張照片停留多久，使用者決定要拼哪一張
  List<double> dwell = List<double>.filled(_photos.length, 0);
  int view = 0;
  late DateTime viewStart = clock.now;
  void _addDwell() {
    dwell[view] += clock.now.difference(viewStart).inMilliseconds / 1000;
    viewStart = clock.now;
  }
  void startBrowse(List<_Photo> list) {
    _photos = list;
    dwell = List<double>.filled(list.length, 0);
    setState(() {
      view = 0;
      seen = 1;
      phase = 'browse';
    });
    viewStart = clock.now;
  }

  // 新增：家人幫忙放的照片，存在這支手機（不上傳）。長者打開遊戲就直接看，不用自己選。
  List<String> saved = [];
  bool demo = false; // 是不是在看示範照片
  _Photo? aiPh; // AI 針對這張照片產生的問題

  @override
  void initState() {
    super.initState();
    _photos = _defaultPhotos; // 換人/重開不殘留上一位使用者的照片清單
    start = clock.now;
    _load();
  }

  Future<void> _load() async {
    final sp = await SharedPreferences.getInstance();
    saved = sp.getStringList('puzzle_photos_${HubStore.profileId}') ?? [];
    await AiHelper.load();
    await MemoryStore.load(); // 家人錄音、長者說的話
    if (!mounted) return;
    if (DeviceInput.canReadAlbum) {
      // App 版：同意過就直接讀相簿；還沒同意就先問一次
      (sp.getBool('album_ok') ?? false) ? openAlbum() : setState(() => phase = 'album');
      return;
    }
    saved.isEmpty ? setState(() => phase = 'source') : browseSaved();
  }

  // 新增（App 版）：按一次同意，讀整個相簿，系統自己挑照片給長者看
  Future<void> openAlbum() async {
    setState(() => phase = 'loading');
    final list = await DeviceInput.readAlbum(max: 30);
    if (!mounted) return;
    if (list == null || list.isEmpty) {
      setState(() => phase = list == null ? 'album' : 'source');
      return;
    }
    final sp = await SharedPreferences.getInstance();
    await sp.setBool('album_ok', true);
    saved = list; // 不存起來，每次打開重新從相簿挑
    browseSaved();
  }

  void browseSaved() {
    demo = false;
    startBrowse([for (int i = 0; i < saved.length; i++) _userPhoto(base64Decode(saved[i]), i)]);
  }

  Future<void> importPhotos() async {
    final add = await DeviceInput.pickPhotos(max: 20 - saved.length);
    if (!mounted || add.isEmpty) return;
    saved = [...saved, ...add];
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setStringList('puzzle_photos_${HubStore.profileId}', saved);
    } catch (_) {}
    setState(() {});
  }

  Future<void> clearPhotos() async {
    saved = [];
    final sp = await SharedPreferences.getInstance();
    await sp.remove('puzzle_photos_${HubStore.profileId}');
    setState(() {});
  }

  // 選好要拼的照片後，在背景請 AI 想問題；拼圖拼完前通常就好了，沒好就用一般問題
  Future<void> askAi(int i) async {
    final p = _photos[i];
    if (p.bytes == null || AiHelper.key.isEmpty) return;
    final m = await AiHelper.photoQuestions(base64Encode(p.bytes!), HubStore.profileName ?? '');
    if (m == null || !mounted || idx != i) return;
    aiPh = _Photo('', '${m['name'] ?? p.name}', '${m['q1']}', [for (final o in m['a1'] as List) '$o'], '${m['q2']}', [for (final o in m['a2'] as List) '$o'],
        '${m['story'] ?? p.story}', p.bytes);
    // 長者還在拼的時候，就先請 Gemini 把 AI 寫的故事唸成真人聲，拼完直接播
    Feel.prefetch(aiPh!.story);
  }

  // 使用者自己點哪張就拼哪張（點照片或「選這張開始」），不靠停留時間自動選。
  Future<void> pickPhoto(int i) async {
    view = i;
    await pickCurrentPhoto();
  }
  double bestDwell = 0;
  bool byDwell = false; // 是不是真的靠停留時間選出來的
  bool? special; // 驗證題：長者說這張特不特別
  int seen = 1; // 看過幾張
  bool get seenAll => seen >= math.min(5, _photos.length);
  Future<void> pickCurrentPhoto() async {
    if (choosing || phase != 'browse') return;
    setState(() => choosing = true);
    _addDwell();
    final best = view;
    // 只記錄選照片前看了多久供分析，不用來決定拼哪張。
    bestDwell = dwell.fold<double>(0, (a, b) => a + b);
    byDwell = false;
    final requested = goal;
    if (requested > 0) grid = requested + 2;
    _pixels = null;
    try {
      final photo = _photos[best];
      final bytes = photo.bytes ?? (await rootBundle.load(photo.src)).buffer.asUint8List();
      final pixels = await PuzzlePreview.sample(bytes);
      _pixels = pixels;
      // 權重 .55/.45 為示範設定、未驗證；格數/歧義度/步數/時間都記錄供之後驗證。
      for (final side in [2,3,4,5]) {
        final ambiguity = PuzzlePreview.ambiguity(pixels, side);
        estimates['$side'] = .55 * (side - 3) / 2 + .45 * ambiguity;
        estimates['amb$side'] = ambiguity;
      }
      if (requested > 0) {
        double error = double.infinity;
        for (final side in [3,4,5]) {
          final delta = (estimates['$side']! - [.25,.55,.85][requested-1]).abs();
          if (delta < error) { error = delta; grid = side; }
        }
      }
    } catch (_) { estimates.clear(); if (requested > 0) grid = requested + 2; }
    ambiguityValue = estimates['amb$grid'];
    if (!mounted) return;
    Feel.say(widget.game, '我們來拼這張照片');
    open(best);
    askAi(best);
  }

  int get n => grid;

  @override
  void dispose() {
    clock.dispose();
    recTimer?.cancel();
    if (recording) Voice.cancelRecord();
    Voice.stop();
    Feel.quiet();
    anim.dispose();
    super.dispose();
  }

  void open(int i) {
    final r = Random();
    playLevel = (HubStore.level['puzzle'] ?? 1).clamp(1, 4).toInt();
    if (goal == 0) { grid=PuzzleDifficulty.size(playLevel); }
    else { playLevel=goal; }
    playStart = clock.now;
    solvedMs = null;
    _same = _pixels == null ? {} : PuzzlePreview.lookalike(_pixels!, n);
    order = List.generate(n * n, (k) => k);
    do {
      order.shuffle(r);
    } while (_solved());
    setState(() {
      idx = i;
      phase = 'play';
      sel = null;
    });
  }

  /// 稱呼：有名字就加上稱呼，，沒有就不加，避免句首只剩一個逗號。
  String _call() => (HubStore.profileName ?? '').trim().isEmpty ? '' : '${HubStore.profileName!.trim()}，';

  bool _solved() => List.generate(n * n, (k) => k).every((k) => order[k] == k || _same.contains(order[k] * 100 + k));

  void tapPiece(int pos) {
    if (phase != 'play' || solvedMs != null || clock.paused) return;
    setState(() {
      if (sel == null) {
        sel = pos;
      } else {
        if (sel != pos) {
          final t = order[sel!];
          order[sel!] = order[pos];
          order[pos] = t;
          moves++;
        }
        sel = null;
      }
    });
    if (_solved()) {
      solvedMs = clock.now.difference(playStart!).inMilliseconds;
      clock.wait(const Duration(milliseconds: 500), () {
        if (!mounted) return;
        setState(() => phase = 'alive');
        anim.forward(from: 0);
        _startAlive();
      });
    }
  }

  void finishPhoto() {
    if (finished || phase != 'check' || solvedMs == null) return;
    finished = true;
    final ok = PuzzleDifficulty.isOk(n, moves);
    final next = goal > 0 ? goal : PuzzleDifficulty.nextLevel(playLevel, HubStore.plays('puzzle').where((r) => r['mode'] == 'puzzle_3_levels_v1').toList(), ok: ok);
    final sec = solvedMs! ~/ 1000;
    final sessionSec = clock.now.difference(start).inSeconds;
    if (next != playLevel) {
      HubStore.level['puzzle'] = next;
      HubStore.log.add({'time': DateTime.now().toIso8601String(), 'game': 'puzzle_level', 'from': playLevel, 'to': next});
    }
    // 拼圖時間只算開始拼到拼好（playStart 起算）；總時間另外標明含看照片與聊天，不混在一起。
    // 成果列維持 4 列，成果頁按鈕（含「看回憶短片」）才不會被擠出 625 畫布按不到。
    showResult(widget.game, 'puzzle', '照片拼好了！', [
      ['拼好的照片', '${(aiPh ?? _photos[idx]).name}・第 $playLevel 級 $n×$n'],
      ['拼圖時間（只算拼圖）', '${sec ~/ 60} 分 ${sec % 60} 秒'],
      ['總時間（含看照片聊天）', '${sessionSec ~/ 60} 分 ${sessionSec % 60} 秒・交換 $moves 次'],
      if (goal > 0) ['切圖方式（電腦估計）', estimates.isEmpty ? '固定網格' : '影像估算・歧義度 ${ambiguityValue?.toStringAsFixed(2) ?? '—'}'] else ['下次格數', '第 $next 級・${PuzzleDifficulty.size(next)}×${PuzzleDifficulty.size(next)}${next == 1 ? '（入門示範）' : ''}'],
    ], {
      'mode': goal == 0 ? 'puzzle_3_levels_v1' : 'puzzle_preview_v1',
      'targetDifficulty': goal, 'gridScores': estimates,
      'gridSize': n, 'ambiguity': ambiguityValue, 'steps': moves,
      'solveSec': sec, 'aged': aged,
      'difficultyNote': '電腦估計難度，非長者實際難度',
      'sec': sec,
      'solveMs': solvedMs,
      'sessionSec': sessionSec,
      'moves': moves,
      'n': n,
      'lvl': playLevel,
      'level': playLevel,
      'nextLevel': next,
      'ok': ok,
      'questionSource': aiPh != null ? 'ai' : (demo ? 'demo' : 'general'),
      // 驗證用：這張是不是靠停留時間選的、看了幾秒、長者說特不特別
      'byDwell': byDwell,
      'dwellSec': double.parse(bestDwell.toStringAsFixed(1)),
      'photos': _photos.length,
      'special': special,
      'demo': demo,
      'told': told, // 長者說給家人聽了幾段
      'familyVoice': familyVoice != null,
    }, (p) {
      if (goal > 0) return '完成了 $n×$n 的照片拼圖。';
      if (p == null || p['mode'] != 'puzzle_3_levels_v1') return '這是第一次的紀錄！完成 $n×$n 拼圖。';
      // 格數不同不能直接比，就不比
      if (p['n'] != n) return '這次是 $n×$n，和上次格數不同，慢慢拼就好。';
      final ps = (p['sec'] as num?)?.toInt(), pm = (p['moves'] as num?)?.toInt();
      if (ps != null && sec < ps) return '比上次快 ${ps - sec} 秒拼好！';
      if (pm != null && moves < pm) return '比上次少換了 ${pm - moves} 次！';
      return '跟上次差不多，慢慢拼就好。';
    });
  }

  /// 人工老化示範：灰階＋低對比＋泛黃（色矩陣）＋顆粒（固定種子噪點）。
  Widget _aged(Widget child) {
    if (!aged) return child;
    const m = <double>[
      .42, .48, .12, 0, 28,
      .38, .44, .10, 0, 18,
      .28, .34, .08, 0, 2,
      0, 0, 0, 1, 0,
    ];
    return Stack(children: [
      ColorFiltered(colorFilter: const ColorFilter.matrix(m), child: child),
      Positioned.fill(child: CustomPaint(painter: _GrainPainter())),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.game;
    final ph = aiPh ?? _photos[idx];
    Widget body;
    if (phase == 'loading') {
      body = Padding(padding: const EdgeInsets.only(top: 140), child: Text('正在打開相簿…', style: ts(g, 30)));
    } else if (phase == 'album') {
      body = Column(children: [
        Text('來看看手機裡的照片', style: ts(g, 36, w: FontWeight.w900)),
        const SizedBox(height: 10),
        Text('按下面的按鈕，手機會問可不可以看照片，\n按「允許」就好。照片只在這支手機上看，不會上傳。', textAlign: TextAlign.center, style: ts(g, 26)),
        const SizedBox(height: 24),
        BigBtn(g, '好，打開我的相簿', primary: true, width: 460, onTap: openAlbum),
        const SizedBox(height: 18),
        BigBtn(g, '先看示範照片', width: 460, onTap: () {
          demo = true;
          startBrowse(_defaultPhotos);
        }),
      ]);
    } else if (phase == 'source') {
      body = Column(children: [
        Text('選擇想看的照片', style: ts(g, 36, w: FontWeight.w900)),
        const SizedBox(height: 10),
        Text('可以先看示範照片，\n也可以自行加入以前的照片。', textAlign: TextAlign.center, style: ts(g, 26)),
        const SizedBox(height: 24),
        BigBtn(g, '先看示範照片', primary: true, width: 460, onTap: () {
          demo = true;
          startBrowse(_defaultPhotos);
        }),
        const SizedBox(height: 18),
        BigBtn(g, '加入自己的照片', width: 460, onTap: () => setState(() => phase = 'family')),
      ]);
    } else if (phase == 'family') {
      body = SizedBox(
        width: 820,
        child: Column(children: [
          Text('照片設定', style: ts(g, 34, w: FontWeight.w900)),
          const SizedBox(height: 6),
          Text('可以加入以前的照片（家人、老家、出遊），最多 20 張。\n照片會縮小後存在這支手機，不會上傳。', textAlign: TextAlign.center, style: ts(g, 22)),
          const SizedBox(height: 8),
          SizedBox(
            height: 70,
            child: saved.isEmpty
                ? Center(child: Text('還沒有照片', style: ts(g, 22, color: C.muted)))
                : ListView(scrollDirection: Axis.horizontal, children: [
                    for (final b in saved)
                      Padding(padding: const EdgeInsets.only(right: 8), child: ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.memory(base64Decode(b), width: 94, height: 70, fit: BoxFit.cover))),
                  ]),
          ),
          const SizedBox(height: 8),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            BigBtn(g, '從相簿選照片（${saved.length}/20）', width: 400, height: 64, onTap: saved.length >= 20 ? null : importPhotos),
            const SizedBox(width: 16),
            BigBtn(g, '全部清除', width: 200, height: 64, onTap: saved.isEmpty ? null : clearPhotos),
          ]),
          const SizedBox(height: 8),
          Text(AiHelper.key.isEmpty ? '照片會留在這台裝置，使用一般聊天問題。' : '已啟用 AI，照片會傳給 Google。請只使用已獲同意的照片。', style: ts(g, 18, color: C.muted)),
          const SizedBox(height: 8),
          BigBtn(g, '好了，開始看照片', primary: true, width: 400, height: 64, onTap: saved.isEmpty ? null : browseSaved),
        ]),
      );
    } else if (phase == 'browse') {
      // 直接選：點照片本身，或按該張下面的「選這張開始」，不用一張一張按下一張。
      body = Column(children: [
        Text('想拼哪一張？點照片就可以開始', style: ts(g, 30, w: FontWeight.w900)),
        const SizedBox(height: 8),
        Wrap(spacing: 12, alignment: WrapAlignment.center, children: [
          for (int i=0;i<4;i++) ChoiceChip(
            label: Text(['循序練習（2×2 入門起）','影像估算・易','影像估算・中','影像估算・難'][i],style: ts(g,20)),
            selected: goal==i, onSelected: choosing ? null : (_) => setState(() => goal=i)),
          ChoiceChip(
            label: Text('人工老化（示範）', style: ts(g, 20)),
            selected: aged,
            onSelected: choosing ? null : (v) => setState(() => aged = v)),
        ]),
        Text('影像估算是電腦估計的難度，不是長者的實際難度', style: ts(g, 18, color: C.muted)),
        const SizedBox(height: 14),
        Wrap(spacing: 18, runSpacing: 18, alignment: WrapAlignment.center, children: [
          for (int i = 0; i < _photos.length; i++)
            SizedBox(width: 296, child: Column(children: [
              GestureDetector(
                onTap: choosing ? null : () => pickPhoto(i),
                child: ClipRRect(borderRadius: BorderRadius.circular(16), child: _img(_photos[i], width: 296, height: 186)),
              ),
              const SizedBox(height: 8),
              Text(_photos[i].name, maxLines: 1, style: ts(g, 22, w: FontWeight.w800)),
              const SizedBox(height: 6),
              BigBtn(g, choosing && view == i ? '準備中…' : '選這張開始', primary: true, width: 296, height: 64, size: 26,
                  onTap: choosing ? null : () => pickPhoto(i)),
            ])),
        ]),
        const SizedBox(height: 10),
        TextButton(onPressed: choosing ? null : () => setState(() => phase = 'family'), child: Text('照片設定', style: ts(g, 20, color: C.muted))),
      ]);
    } else if (phase == 'play') {
      const w = 600.0, h = 400.0;
      body = Row(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [
        Container(
          width: w + 12,
          height: h + 12,
          padding: const EdgeInsets.all(6),
          decoration: BoxDecoration(color: C.border, borderRadius: BorderRadius.circular(16)),
          child: Wrap(
            spacing: 0,
            runSpacing: 0,
            children: List.generate(n * n, (pos) {
              final pc = order[pos];
              final pw = w / n, phh = h / n;
              return GestureDetector(
                onTap: () => tapPiece(pos),
                child: Container(
                  width: pw,
                  height: phh,
                  decoration: BoxDecoration(border: Border.all(color: sel == pos ? C.accent : C.card, width: sel == pos ? 6 : 1.5)),
                  child: ClipRect(
                    child: OverflowBox(
                      maxWidth: w,
                      maxHeight: h,
                      alignment: Alignment(n == 1 ? 0 : -1 + 2 * (pc % n) / (n - 1), n == 1 ? 0 : -1 + 2 * (pc ~/ n) / (n - 1)),
                      child: _aged(_img(ph, width: w, height: h)),
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
        const SizedBox(width: 20),
        SizedBox(
          width: 250,
          child: Column(children: [
            Text('原來的樣子', style: ts(g, 22, color: C.muted)),
            ClipRRect(borderRadius: BorderRadius.circular(12), child: _aged(_img(ph, width: 250, height: 166))),
            const SizedBox(height: 14),
            Text('交換 $moves 次', style: ts(g, 24, w: FontWeight.w700)),
            Text('第 $playLevel 級・$n×$n', style: ts(g, 22, w: FontWeight.w700)),
            Text(sel == null ? '① 先點一塊\n（不用拖曳）' : '② 再點另一塊\n就交換位置', textAlign: TextAlign.center, style: ts(g, 22, color: C.accent, w: FontWeight.w700)),
          ]),
        ),
      ]);
    } else if (phase == 'alive') {
      // 拼完的獎勵：照片從黃黑色「顯影」成彩色、鏡頭慢慢推近，故事一個字一個字出來（跟回憶短片同一套效果）
      final t = Curves.easeInOut.transform(anim.value);
      final sec = anim.value * 8;
      final develop = Curves.easeInOut.transform((anim.value / .5).clamp(0, 1)); // 前 4 秒慢慢顯影
      final shown = ph.story.substring(0, (sec / .18).floor().clamp(0, ph.story.length));
      body = Column(children: [
        Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: const Color(0xFFFBF6EA), borderRadius: BorderRadius.circular(8), boxShadow: const [BoxShadow(color: Colors.black38, blurRadius: 14, offset: Offset(0, 6))]),
          child: ClipRect(
            child: SizedBox(
              width: 580,
              height: 280,
              child: ColorFiltered(
                colorFilter: ColorFilter.matrix(developMatrix(develop)),
                child: Transform.scale(scale: 1 + t * .1, alignment: Alignment(-.5 + t, 0), child: _img(ph, width: 580, height: 280)),
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        if (familyVoice != null)
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            const Icon(Icons.graphic_eq_rounded, color: C.accent, size: 30),
            const SizedBox(width: 8),
            Text('家人錄給您的話', style: ts(g, 26, w: FontWeight.w800, color: C.accent)),
          ]),
        SizedBox(
          width: 820,
          // 先用透明字把位置排好，字一個一個出來時版面才不會跳
          child: Stack(children: [
            Text(ph.story, textAlign: TextAlign.center, style: ts(g, 26, color: Colors.transparent).copyWith(height: 1.5)),
            Positioned.fill(child: Text(shown, textAlign: TextAlign.center, style: ts(g, 26).copyWith(height: 1.5))),
          ]),
        ),
        const SizedBox(height: 10),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          if (familyVoice != null) ...[
            BigBtn(g, '再聽一次', quiet: true, width: 200, onTap: () => Voice.play(familyVoice!)),
            const SizedBox(width: 16),
          ],
          BigBtn(g, '繼續', primary: true, width: 240, onTap: () {
            Voice.stop();
            Feel.quiet();
            setState(() => phase = 'q1');
          }),
        ]),
      ]);
    } else if (phase == 'check') {
      // 新增：驗證「看最久＝有感觸」準不準。記錄長者的回答，之後可以算準確率
      body = Column(children: [
        ClipRRect(borderRadius: BorderRadius.circular(14), child: _img(ph, width: 360, height: 200)),
        const SizedBox(height: 14),
        Talk(g, '${_call()}這張照片對您來說特別嗎？'),
        const SizedBox(height: 14),
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          BigBtn(g, '很特別', primary: true, width: 260, height: 72, onTap: () {
            special = true;
            finishPhoto();
          }),
          const SizedBox(width: 20),
          BigBtn(g, '普通', width: 260, height: 72, onTap: () {
            special = false;
            finishPhoto();
          }),
        ]),
      ]);
    } else {
      final q = phase == 'q1' ? ph.q1 : ph.q2;
      final opts = phase == 'q1' ? ph.a1 : ph.a2;
      body = Column(children: [
        ClipRRect(borderRadius: BorderRadius.circular(14), child: _img(ph, width: 360, height: 200)),
        const SizedBox(height: 14),
        Talk(g, recording ? '請說說看，說完按「說好了」' : '${_call()}$q'),
        const SizedBox(height: 14),
        if (recording)
          // 錄音中：只留兩個按鈕，不會按錯
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            const Icon(Icons.mic_rounded, color: C.accent, size: 44),
            const SizedBox(width: 8),
            Text('錄音中　$recSec 秒', style: ts(g, 30, w: FontWeight.w900, color: C.accent)),
            const SizedBox(width: 24),
            BigBtn(g, '說好了', primary: true, width: 220, height: 72, onTap: () => stopTell(save: true)),
            const SizedBox(width: 16),
            BigBtn(g, '不錄了', quiet: true, width: 180, height: 72, onTap: () => stopTell(save: false)),
          ])
        else ...[
          // 選項是給不想說話的時候按的；想多說就按「我想說給家人聽」
          Wrap(spacing: 16, runSpacing: 14, alignment: WrapAlignment.center, children: [
            for (final o in opts)
              BigBtn(g, o, width: 300, height: 72, onTap: () {
                answers.add(o);
                recNote = null;
                if (phase == 'q1') {
                  setState(() => phase = 'q2');
                } else {
                  setState(() => phase = 'check');
                }
              }),
            BigBtn(g, '我想說給家人聽', primary: true, width: 300, height: 72, onTap: startTell),
          ]),
          if (recNote != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(recNote!, style: ts(g, 20, w: FontWeight.w700, color: C.accent))),
        ],
      ]);
    }
    return Scene(
      child: Stack(children: [
        TopBar(g, '懷舊拼圖', clock: clock, onPause: () { Voice.stop(); if (recording) stopTell(save: true); }, howToKey: 'puzzle', howTo: const ['先選一張照片。', '點兩塊，它們就會交換位置，把照片拼回來。', '拼好之後，聊聊這張照片的故事。'], sub: phase == 'play' ? '第 $playLevel 級・${sel == null ? '點第一塊' : '點另一塊交換'}' : null, onHome: () {
          HubStore.queue = [];
          goHub(g);
        }),
        // 內容太高時可捲動，底部留白，確保最下面的按鈕完整在 625 畫布內、不被切掉。
        Positioned(left: 24, right: 24, top: 96, bottom: 12,
            child: SingleChildScrollView(padding: const EdgeInsets.only(bottom: 28), child: Align(alignment: Alignment.topCenter, child: body))),
      ]),
    );
  }
}


class _GrainPainter extends CustomPainter {
  @override
  void paint(Canvas c, Size s) {
    final r = Random(7); // 固定種子，顆粒位置不跳動
    final paint = Paint()..color = const Color(0x33000000);
    for (int i = 0; i < 900; i++) {
      c.drawCircle(Offset(r.nextDouble() * s.width, r.nextDouble() * s.height),
          r.nextDouble() * 1.6, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter o) => false;
}
