// 【負責人：張芷瑜（共用檔案，大家都可以改，改之前在群組說一聲）】
// 新增：回憶短片用的聲音——家人錄音（錄、播）和背景音樂。
// - 家人錄音：在家人頁對一張照片錄一段話（最多 30 秒），存在這台裝置；短片播到那張照片時放出來。
//   依據 N20 Waszynski 2018：家人預錄的影片，在觀看當下比自然影片、一般照護更能安撫長者。
// - 背景音樂：自己做的輕音樂（沒有歌詞、沒有版權問題），小聲墊在旁白底下。
//   沒有歌詞是為了不跟旁白、家人的聲音搶（設計考量）。家人挑長者熟悉的歌列為未來功能（N24–N26、N28）。
// 網頁版和 App 版都用同一套（record 錄音、audioplayers 播放），只有「讀錄好的檔案」分兩版。
import 'dart:async';
import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:mystore/core/device_input.dart';
import 'package:record/record.dart';
import 'package:mystore/core/voice_io.dart' if (dart.library.js_interop) 'package:mystore/core/voice_web.dart' as io;

class Voice {
  static const maxSec = 30;
  static AudioRecorder? _rec;
  static String _mime = 'audio/mp4';

  /// 開始錄音；沒有麥克風權限回傳 false
  static Future<bool> startRecord() async {
    // 開始錄音前先安靜，避免旁白／上一段錄音被錄進去或跟錄音重疊
    onPlayStart?.call();
    await stop();
    try {
      _rec ??= AudioRecorder();
      if (!await _rec!.hasPermission()) return false;
      // 網頁版 Chrome 用 opus（檔案小）、Safari 不支援就用 aac；App 版用 aac
      var enc = AudioEncoder.aacLc;
      _mime = 'audio/mp4';
      if (kIsWeb && await _rec!.isEncoderSupported(AudioEncoder.opus)) {
        enc = AudioEncoder.opus;
        _mime = 'audio/webm';
      }
      // 32 kbps 講話夠清楚；30 秒約 120 KB（瀏覽器的儲存空間只有約 5 MB，不能給太大）
      await _rec!.start(RecordConfig(encoder: enc, bitRate: 32000, sampleRate: 16000, numChannels: 1), path: await io.tempPath());
      return true;
    } catch (_) {
      return false;
    }
  }

  /// 停止錄音，回傳 {b64, mime}；失敗回傳 null
  static Future<Map<String, String>?> stopRecord() async {
    try {
      final p = await _rec?.stop();
      if (p == null) return null;
      final bytes = await io.readRecorded(p);
      if (bytes == null || bytes.length < 800) return null; // 太短（不到半秒）就不要
      return {'b64': base64Encode(bytes), 'mime': _mime};
    } catch (_) {
      return null;
    }
  }

  static Future<void> cancelRecord() async {
    try {
      await _rec?.cancel();
    } catch (_) {}
  }

  // ===== 播家人錄音 =====
  static AudioPlayer? _voice;
  static int _playSeq = 0;
  static int _playingSeq = 0;

  /// 現在有沒有在播家人錄音。UI 可用 ValueListenableBuilder 顯示指示，
  /// 點按呼叫 Voice.stop()（或 Feel.quiet()，那個會連旁白一起停）。
  static final isSpeaking = ValueNotifier<bool>(false);

  /// 家人錄音開始播之前要先停掉的東西（Feel 註冊進來停旁白＋TTS），
  /// 避免家人錄音和旁白兩個播放器同時出聲。Feel.quiet() 則反過來停這裡。
  static void Function()? onPlayStart;

  static AudioPlayer _player() {
    if (_voice == null) {
      _voice = AudioPlayer();
      _voice!.onPlayerComplete.listen((_) {
        if (_playingSeq == _playSeq) isSpeaking.value = false;
      });
    }
    return _voice!;
  }

  static Source _src(Map<String, String> v) {
    // 網頁版用 data 網址最穩；App 版直接給位元組
    if (kIsWeb) return UrlSource('data:${v['mime']};base64,${v['b64']}');
    return BytesSource(base64Decode(v['b64']!), mimeType: v['mime']);
  }

  /// 播一段錄音，回傳長度（拿不到就 null）
  static Future<Duration?> play(Map<String, String> v) async {
    final seq = ++_playSeq;
    onPlayStart?.call(); // 先停旁白／TTS，不要和家人錄音重疊
    isSpeaking.value = true;
    if (DeviceInput.hasNarrator) {
      // 網頁版：和旁白共用已解鎖的 <audio>，回憶故事自動換頁時家人錄音才放得出來
      final (ok, d) = await DeviceInput.playNarration('data:${v['mime']};base64,${v['b64']}');
      if (seq != _playSeq) return null;
      if (ok) {
        _playingSeq = seq;
        // 共用元素的播完事件歸旁白用；這裡照長度熄掉「說話中」
        Timer(d ?? const Duration(seconds: 12), () {
          if (_playingSeq == seq && _playSeq == seq) isSpeaking.value = false;
        });
      } else {
        isSpeaking.value = false;
      }
      return d;
    }
    try {
      await _player().stop(); // 同一個播放器先停上一段，不會兩段錄音一起播
      if (seq != _playSeq) return null; // 已被下一段／stop 取代
      await _player().setSource(_src(v));
      if (seq != _playSeq) return null;
      Duration? d;
      try {
        d = await _player().getDuration().timeout(const Duration(seconds: 2));
      } catch (_) {}
      if (seq != _playSeq) return null; // 等長度期間被停掉就不要自己播出來
      await _player().resume();
      if (seq != _playSeq) return null;
      _playingSeq = seq;
      return d;
    } catch (_) {
      if (seq == _playSeq) isSpeaking.value = false;
      return null;
    }
  }

  static Future<void> stop() async {
    _playSeq++; // 讓還在載入的 play() 作廢，停了就不會事後自己播出來
    isSpeaking.value = false;
    if (DeviceInput.hasNarrator) DeviceInput.stopNarration();
    try {
      await _voice?.stop();
    } catch (_) {}
  }

  // ===== 背景音樂 =====
  static AudioPlayer? _music;
  static bool _musicOn = false;
  static const musicAsset = 'lib/assets/audio/short_music.mp3';

  static Future<void> startMusic({double volume = .2}) async {
    _musicOn = true;
    try {
      _music ??= AudioPlayer()..audioCache = AudioCache(prefix: '');
      await _music!.setReleaseMode(ReleaseMode.loop);
      await _music!.setVolume(volume);
      // 同一個播放器 play 會換掉舊的，不會兩首音樂疊在一起
      await _music!.play(AssetSource(musicAsset), volume: volume);
    } catch (_) {}
  }

  /// 家人說話時把音樂調小，說完再調回來
  static Future<void> musicVolume(double v) async {
    try {
      await _music?.setVolume(v);
    } catch (_) {}
  }

  static Future<void> pauseMusic() async {
    try {
      await _music?.pause();
    } catch (_) {}
  }

  static Future<void> resumeMusic() async {
    if (!_musicOn) return; // 已 stopMusic 的音樂不要被 resume 叫回來
    try {
      await _music?.resume();
    } catch (_) {}
  }

  static Future<void> stopMusic() async {
    _musicOn = false;
    try {
      await _music?.stop();
    } catch (_) {}
  }
}
