import 'dart:async';
// 【負責人：張芷瑜（共用檔案，大家都可以改，改之前在群組說一聲）】
// 網頁版：用瀏覽器的 deviceorientation（傾斜）與 getUserMedia（麥克風）
import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:web/web.dart' as web;

class DeviceInput {
  static JSFunction? _orientFn;
  static double? _zero;

  /// 回傳 true 表示有收到感測資料；angle 為 0–90 度（往前傾倒茶的角度）
  static Future<bool> startTilt(void Function(double angle) onAngle) async {
    try {
      final doe = globalContext['DeviceOrientationEvent'];
      if (doe != null && (doe as JSObject).has('requestPermission')) {
        final r = await (doe.callMethod<JSPromise<JSString>>('requestPermission'.toJS)).toDart;
        if (r.toDart != 'granted') return false;
      }
    } catch (_) {}
    var got = false;
    _zero = null;
    _orientFn = ((web.DeviceOrientationEvent e) {
      final beta = e.beta, gamma = e.gamma;
      if (beta == null || gamma == null) return;
      final a = web.window.screen.orientation.angle;
      double v = (a == 90 || a == 270) ? beta : gamma;
      if (a == 270) v = -v;
      _zero ??= v;
      got = true;
      onAngle(((v - _zero!).abs()).clamp(0, 90).toDouble());
    }).toJS;
    web.window.addEventListener('deviceorientation', _orientFn);
    await Future.delayed(const Duration(milliseconds: 1500));
    if (!got) stopTilt();
    return got;
  }

  static void stopTilt() {
    if (_orientFn != null) web.window.removeEventListener('deviceorientation', _orientFn);
    _orientFn = null;
  }

  static web.MediaStream? _stream;
  static web.AudioContext? _ctx;
  static web.AnalyserNode? _an;
  static double _floor = 0.01;

  static Future<bool> startMic() async {
    try {
      // 關掉降噪和自動音量，吹氣聲才不會被當成雜音濾掉
      final c = web.MediaStreamConstraints(audio: {'echoCancellation': false, 'noiseSuppression': false, 'autoGainControl': false}.jsify()!);
      _stream = await web.window.navigator.mediaDevices.getUserMedia(c).toDart;
      _ctx = web.AudioContext();
      final src = _ctx!.createMediaStreamSource(_stream!);
      _an = _ctx!.createAnalyser();
      _an!.fftSize = 1024;
      src.connect(_an!);
      // 量 1 秒環境音當基準
      double s = 0;
      for (int i = 0; i < 20; i++) {
        await Future.delayed(const Duration(milliseconds: 50));
        s += _rms();
      }
      _floor = s / 20;
      _peak = 0.03;
      return true;
    } catch (_) {
      stopMic();
      return false;
    }
  }

  static double _rms() {
    if (_an == null) return 0;
    final buf = Float32List(1024);
    _an!.getFloatTimeDomainData(buf.toJS);
    double s = 0;
    for (final v in buf) {
      s += v * v;
    }
    return math.sqrt(s / buf.length);
  }

  static double _peak = 0.03;

  /// 0 左右＝沒吹；1 左右＝用力吹。
  /// 靈敏度會自動調整：以這次練習吹過最大的聲音當「用力吹」，
  /// 所以不管手機麥克風靈敏不靈敏、離嘴巴遠或近，都吹得起來。
  static double micLevel() {
    final r = _rms() - _floor * 1.2;
    if (r > _peak) _peak = r;
    _peak = (_peak * 0.9995).clamp(0.015, 1.0); // 慢慢回落，避免一次大聲之後就很難吹
    return (r / (_peak * 0.8)).clamp(0, 1.2).toDouble();
  }

  static void pauseMic(bool paused) {
    final stream = _stream;
    if (stream == null) return;
    for (final track in stream.getAudioTracks().toDart) {
      track.enabled = !paused;
    }
  }

  static void stopMic() {
    final tracks = _stream?.getTracks().toDart ?? [];
    for (final t in tracks) {
      t.stop();
    }
    _stream = null;
    _ctx?.close();
    _ctx = null;
    _an = null;
  }

  // ===== 旁白／家人錄音：網頁版固定用同一個 <audio> 元素 =====
  // 為什麼：audioplayers 網頁版每換一句就新建一個 <audio>。iPad／iPhone Safari
  // 只准「手指點下去當下」新建的元素出聲，換題、倒數、計時器自動唸的句子
  // 都會被擋（症狀：要點一下才有聲音）。同一個元素只要在點擊中播過一次就算
  // 解鎖，之後換 src 自動播都可以。第一次點畫面時播一小段無聲音完成解鎖。
  static web.HTMLAudioElement? _narr;
  static void Function()? onNarrationEnd;
  static const bool hasNarrator = true;
  static const _silentWav = 'data:audio/wav;base64,UklGRiQAAABXQVZFZm10IBAAAAABAAEAQB8AAEAfAAABAAgAZGF0YQAAAAA=';

  static web.HTMLAudioElement _el() {
    if (_narr == null) {
      final el = web.HTMLAudioElement()..preload = 'auto';
      el.onended = ((web.Event _) {
        if (el.src != _silentWav) onNarrationEnd?.call();
      }).toJS;
      _narr = el;
    }
    return _narr!;
  }

  static bool _unlockInstalled = false;

  /// 在 main() 呼叫一次。每次點畫面（捕獲階段，比 Flutter 先收到）：
  /// 旁白元素沒在播就播一下無聲音；音效的 AudioContext 也順便 resume。
  static void installAudioUnlock() {
    if (_unlockInstalled) return;
    _unlockInstalled = true;
    final h = ((web.Event _) {
      try {
        final el = _el();
        if (el.paused) {
          el.src = _silentWav;
          el.play().toDart.catchError((_) => null);
        }
      } catch (_) {}
      try {
        _sfx ??= web.AudioContext();
        if (_sfx!.state == 'suspended') _sfx!.resume();
      } catch (_) {}
    }).toJS;
    for (final ev in ['pointerdown', 'touchend', 'keydown']) {
      web.document.addEventListener(ev, h, true.toJS);
    }
  }

  /// 播一段旁白（網址可以是 assets/... 或 data:）。回傳 (有沒有播出來, 長度)
  static Future<(bool, Duration?)> playNarration(String url, {double rate = 1.0}) async {
    final el = _el();
    try {
      el.pause();
      el.src = url;
      el.defaultPlaybackRate = rate;
      el.playbackRate = rate;
      await el.play().toDart;
      final d = el.duration;
      return (true, d.isFinite && d > 0 ? Duration(milliseconds: (d * 1000).round()) : null);
    } catch (_) {
      return (false, null);
    }
  }

  static void stopNarration() {
    try {
      _narr?.pause();
    } catch (_) {}
  }

  // ===== 音效：用 WebAudio 合成，不需要音檔 =====
  static web.AudioContext? _sfx;
  static void tone(String kind) {
    try {
      _sfx ??= web.AudioContext();
      final ctx = _sfx!;
      final now = ctx.currentTime;
      // [頻率, 開始秒, 長度]
      const notes = {
        'correct': [[880.0, 0.0, .12], [1320.0, .1, .18]],
        'wrong': [[330.0, 0.0, .18], [262.0, .14, .22]],
        'pop': [[520.0, 0.0, .06], [780.0, .04, .08]],
        'tap': [[660.0, 0.0, .05]],
        'clear': [[523.0, 0.0, .14], [659.0, .12, .14], [784.0, .24, .14], [1047.0, .36, .3]],
        'star': [[1568.0, 0.0, .1], [2093.0, .08, .14]],
        'whack': [[200.0, 0.0, .08], [140.0, .05, .1]],
        'beat': [[150.0, 0.0, .12], [90.0, .02, .16]], // 記憶打地鼠的鼓聲
      };
      for (final n in notes[kind] ?? const []) {
        final o = ctx.createOscillator();
        final g = ctx.createGain();
        o.type = kind == 'whack' ? 'square' : 'sine';
        o.frequency.value = n[0];
        final t0 = now + n[1];
        g.gain.setValueAtTime(0.0001, t0);
        g.gain.exponentialRampToValueAtTime(kind == 'whack' ? .12 : .25, t0 + .01);
        g.gain.exponentialRampToValueAtTime(0.0001, t0 + n[2]);
        o.connect(g);
        g.connect(ctx.destination);
        o.start(t0);
        o.stop(t0 + n[2] + .05);
      }
    } catch (_) {}
  }

  // ===== 語音唸題目：優先挑瀏覽器裡最自然的台灣國語（依孫子／孫女性別） =====
  static void speak(String text, {bool female = false}) {
    try {
      final s = web.window.speechSynthesis;
      s.cancel();
      final u = web.SpeechSynthesisUtterance(text);
      u.lang = 'zh-TW';
      u.rate = .88;
      final tw = s.getVoices().toDart.where((v) => v.lang.startsWith('zh-TW') || v.lang.startsWith('zh_TW')).toList();
      if (tw.isNotEmpty) {
        final prefs = female
            ? ['hsiaochen', 'hsiaoyu', 'meijia', 'yating', 'google', 'female', '女']
            : ['yunjhe', 'zhiwei', 'han', 'google', 'male', '男'];
        web.SpeechSynthesisVoice? picked;
        for (final p in prefs) {
          for (final v in tw) {
            if (v.name.toLowerCase().contains(p)) {
              picked = v;
              break;
            }
          }
          if (picked != null) break;
        }
        u.voice = picked ?? tw.first;
      }
      s.speak(u);
    } catch (_) {}
  }

  static void stopSpeak() {
    try {
      web.window.speechSynthesis.cancel();
    } catch (_) {}
  }

  // 網頁版不能讀整個相簿（App 版才可以）
  static const canReadAlbum = false;
  static Future<List<String>?> readAlbum({int max = 30}) async => null;

  // 新增：一次選很多張照片（懷舊拼圖用，由家人幫忙選）。
  // 瀏覽器規定一定要在選擇視窗裡選，網頁不能自己讀整個相簿。
  // 每張縮到最長邊 800 像素、存成 JPEG 文字（base64），才放得進手機的瀏覽器儲存空間。
  static Future<List<String>> pickPhotos({int max = 20}) async {
    final input = web.HTMLInputElement()
      ..type = 'file'
      ..accept = 'image/*'
      ..multiple = true;
    final done = Completer<List<String>>();
    Future<void> readSelection() async {
      final out = <String>[];
      final files = input.files;
      if (files != null) {
        for (var i = 0; i < files.length && out.length < max; i++) {
          try {
            final bmp = await web.window.createImageBitmap(files.item(i)!).toDart;
            final k = math.min(1.0, 800 / math.max(bmp.width, bmp.height));
            final cv = web.HTMLCanvasElement()
              ..width = (bmp.width * k).round()
              ..height = (bmp.height * k).round();
            (cv.getContext('2d') as web.CanvasRenderingContext2D).drawImage(bmp, 0, 0, cv.width, cv.height);
            final url = cv.toDataURL('image/jpeg', 0.7.toJS);
            out.add(url.substring(url.indexOf(',') + 1));
          } catch (_) {}
        }
      }
      if (!done.isCompleted) done.complete(out);
    }

    input.onchange = ((web.Event _) { unawaited(readSelection()); }).toJS;
    input.oncancel = ((web.Event _) {
      if (!done.isCompleted) done.complete([]);
    }).toJS;
    input.click();
    return done.future;
  }
}
