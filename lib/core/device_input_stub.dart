import 'dart:typed_data';
// 【負責人：張芷瑜（共用檔案，大家都可以改，改之前在群組說一聲）】
// 非網頁平台：先不接感測器，遊戲會自動改用滑桿或按鈕。
// 之後做 Android／iOS 版時，可改用 sensors_plus（傾斜）與 record（麥克風音量）。
class DeviceInput {
  static Future<bool> startTilt(void Function(double angle) onAngle) async => false;
  static void stopTilt() {}
  static Future<bool> startMic() async => false;
  static double micLevel() => 0;
  static void stopMic() {}
  static void tone(String kind) {}
  static void speak(String text) {}
  static void stopSpeak() {}
  static Future<List<Uint8List>> pickImages() async => [];
}
