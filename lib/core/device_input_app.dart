// 【負責人：張芷瑜（共用檔案，大家都可以改，改之前在群組說一聲）】
// App 版（Android／iPhone）：用手機原生的感測器，跟網頁版（device_input_web.dart）功能一樣。
// 傾斜：sensors_plus 加速度計；麥克風：record 錄音串流算音量；唸題目：flutter_tts；
// 音效：程式產生的嗶聲（audioplayers 播放）；相簿：photo_manager（按一次同意就能讀整個相簿）。
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:audioplayers/audioplayers.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:record/record.dart';
import 'package:sensors_plus/sensors_plus.dart';

class DeviceInput {
  // ===== 旁白：App 版直接用 audioplayers（沒有瀏覽器自動播放限制），這些是空殼 =====
  static const bool hasNarrator = false;
  static void Function()? onNarrationEnd;
  static void installAudioUnlock() {}
  static Future<(bool, Duration?)> playNarration(String url, {double rate = 1.0}) async => (false, null);
  static void stopNarration() {}

  // ===== 傾斜（泡茶）=====
  static StreamSubscription<AccelerometerEvent>? _acc;
  static double? _zero;

  /// 回傳 true 表示有收到感測資料；angle 為 0–90 度（往旁邊傾倒茶的角度）
  static Future<bool> startTilt(void Function(double angle) onAngle) async {
    var got = false;
    _zero = null;
    double sm = 0;
    _acc = accelerometerEventStream(samplingPeriod: SensorInterval.gameInterval).listen((e) {
      // 橫拿手機時，左右傾斜＝繞著手機短邊轉
      final v = math.atan2(e.y, e.z) * 180 / math.pi;
      sm = got ? sm * .7 + v * .3 : v;
      _zero ??= sm;
      got = true;
      onAngle(((sm - _zero!).abs()).clamp(0, 90).toDouble());
    }, onError: (_) {});
    await Future.delayed(const Duration(milliseconds: 1500));
    if (!got) stopTilt();
    return got;
  }

  static void stopTilt() {
    _acc?.cancel();
    _acc = null;
  }

  // ===== 麥克風（三球呼吸）=====
  static AudioRecorder? _rec;
  static StreamSubscription<Uint8List>? _micSub;
  static double _last = 0, _floor = 0.01, _peak = 0.03;

  static Future<bool> startMic() async {
    try {
      _rec = AudioRecorder();
      if (!await _rec!.hasPermission()) return false;
      final st = await _rec!.startStream(const RecordConfig(
        encoder: AudioEncoder.pcm16bits,
        sampleRate: 16000,
        numChannels: 1,
        autoGain: false, // 關掉自動音量和降噪，吹氣聲才不會被當雜音濾掉
        echoCancel: false,
        noiseSuppress: false,
      ));
      _micSub = st.listen((b) {
        final d = ByteData.sublistView(b);
        double s = 0;
        final n = b.length ~/ 2;
        for (int i = 0; i < n; i++) {
          final v = d.getInt16(i * 2, Endian.little) / 32768;
          s += v * v;
        }
        if (n > 0) _last = math.sqrt(s / n);
      });
      // 量 1 秒環境音當基準
      double s = 0;
      for (int i = 0; i < 20; i++) {
        await Future.delayed(const Duration(milliseconds: 50));
        s += _last;
      }
      _floor = s / 20;
      _peak = 0.03;
      return true;
    } catch (_) {
      stopMic();
      return false;
    }
  }

  /// 0 左右＝沒吹；1 左右＝用力吹（跟網頁版一樣會自動調整靈敏度）
  static double micLevel() {
    final r = _last - _floor * 1.2;
    if (r > _peak) _peak = r;
    _peak = (_peak * 0.9995).clamp(0.015, 1.0);
    return (r / (_peak * 0.8)).clamp(0, 1.2).toDouble();
  }

  static void pauseMic(bool paused) {
    if (_micSub == null) return;
    if (paused) {
      _rec?.pause();
    } else {
      _rec?.resume();
    }
  }

  static void stopMic() {
    _micSub?.cancel();
    _micSub = null;
    _rec?.stop().catchError((_) => null);
    _rec?.dispose();
    _rec = null;
    _last = 0;
  }

  // ===== 音效：程式產生嗶聲，不需要音檔 =====
  static const _notes = {
    'correct': [[880.0, 0.0, .12], [1320.0, .1, .18]],
    'wrong': [[330.0, 0.0, .18], [262.0, .14, .22]],
    'pop': [[520.0, 0.0, .06], [780.0, .04, .08]],
    'tap': [[660.0, 0.0, .05]],
    'clear': [[523.0, 0.0, .14], [659.0, .12, .14], [784.0, .24, .14], [1047.0, .36, .3]],
    'star': [[1568.0, 0.0, .1], [2093.0, .08, .14]],
    'whack': [[200.0, 0.0, .08], [140.0, .05, .1]],
    'beat': [[150.0, 0.0, .12], [90.0, .02, .16]], // 記憶打地鼠的鼓聲
  };
  static final _wav = <String, Uint8List>{};
  static final _players = <AudioPlayer>[];

  static Uint8List _make(String kind) {
    const sr = 22050;
    final notes = _notes[kind] ?? const [];
    double end = 0;
    for (final n in notes) {
      end = math.max(end, n[1] + n[2] + .05);
    }
    final len = (end * sr).ceil();
    final pcm = Float64List(len);
    for (final n in notes) {
      final f = n[0], t0 = n[1], dur = n[2];
      final a = kind == 'whack' ? .35 : .5;
      for (int i = (t0 * sr).floor(); i < math.min(len, ((t0 + dur) * sr).ceil()); i++) {
        final t = i / sr - t0;
        final env = math.min(1.0, t / .01) * math.pow(0.0005, t / dur);
        var w = math.sin(2 * math.pi * f * t);
        if (kind == 'whack') w = w >= 0 ? 1 : -1;
        pcm[i] += a * env * w;
      }
    }
    final bd = ByteData(44 + len * 2);
    void str(int o, String s) => s.codeUnits.asMap().forEach((i, c) => bd.setUint8(o + i, c));
    str(0, 'RIFF');
    bd.setUint32(4, 36 + len * 2, Endian.little);
    str(8, 'WAVEfmt ');
    bd.setUint32(16, 16, Endian.little);
    bd.setUint16(20, 1, Endian.little);
    bd.setUint16(22, 1, Endian.little);
    bd.setUint32(24, sr, Endian.little);
    bd.setUint32(28, sr * 2, Endian.little);
    bd.setUint16(32, 2, Endian.little);
    bd.setUint16(34, 16, Endian.little);
    str(36, 'data');
    bd.setUint32(40, len * 2, Endian.little);
    for (int i = 0; i < len; i++) {
      bd.setInt16(44 + i * 2, (pcm[i].clamp(-1.0, 1.0) * 32000).round(), Endian.little);
    }
    return bd.buffer.asUint8List();
  }

  static void tone(String kind) {
    try {
      final w = _wav.putIfAbsent(kind, () => _make(kind));
      if (_players.length < 4) _players.add(AudioPlayer());
      final p = _players.removeAt(0);
      _players.add(p);
      p.stop().then((_) => p.play(BytesSource(w, mimeType: 'audio/wav')));
    } catch (_) {}
  }

  // ===== 唸題目 =====
  static FlutterTts? _tts;
  static Future<void> speak(String text, {bool female = false}) async {
    try {
      if (_tts == null) {
        _tts = FlutterTts();
        await _tts!.setLanguage('zh-TW');
        await _tts!.setSpeechRate(.45);
      }
      await _tts!.setPitch(female ? 1.08 : 0.94);
      await _tts!.stop();
      await _tts!.speak(text);
    } catch (_) {}
  }

  static void stopSpeak() {
    _tts?.stop();
  }

  // ===== 相簿（懷舊拼圖）=====
  /// App 版可以「按一次同意就讀整個相簿」；網頁版不行（只能一張一張選）
  static const canReadAlbum = true;

  /// 讀整個相簿，挑出最多 [max] 張給長者看：
  /// 1. 跳過截圖；2. 優先放一年以前拍的照片（比較可能是回憶），不夠再補新的；3. 每張縮小成 JPEG。
  /// 只在手機上讀，不會上傳。回傳 null 表示長者／家人沒有同意。
  static Future<List<String>?> readAlbum({int max = 30}) async {
    final ps = await PhotoManager.requestPermissionExtend();
    if (!ps.hasAccess) return null;
    final paths = await PhotoManager.getAssetPathList(type: RequestType.image, onlyAll: true);
    if (paths.isEmpty) return [];
    final total = await paths.first.assetCountAsync;
    final all = await paths.first.getAssetListRange(start: 0, end: math.min(total, 2000));
    bool shot(AssetEntity a) {
      final s = '${a.title ?? ''} ${a.relativePath ?? ''}'.toLowerCase();
      return s.contains('screenshot') || s.contains('截圖') || s.contains('螢幕') || s.contains('screen_recording');
    }
    final ok = all.where((a) => !shot(a) && a.width >= 300 && a.height >= 300).toList();
    final yearAgo = DateTime.now().subtract(const Duration(days: 365));
    final old = ok.where((a) => a.createDateTime.isBefore(yearAgo)).toList()..shuffle();
    final recent = ok.where((a) => !a.createDateTime.isBefore(yearAgo)).toList()..shuffle();
    final pick = [...old, ...recent].take(max).toList();
    final out = <String>[];
    for (final a in pick) {
      final b = await a.thumbnailDataWithSize(const ThumbnailSize(800, 800), quality: 75);
      if (b != null) out.add(base64Encode(b));
    }
    return out;
  }

  /// 網頁版用的「一張一張選」；App 版改用 readAlbum
  static Future<List<String>> pickPhotos({int max = 20}) async => (await readAlbum(max: max)) ?? [];
}
