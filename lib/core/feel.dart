// 【負責人：張芷瑜（共用檔案，大家都可以改，改之前在群組說一聲）】
// 新增：音效與語音（依設定「聲音」「幫我唸出題目」決定要不要出聲）
import 'package:mystore/main_game.dart';
import 'package:mystore/core/device_input.dart';

class Feel {
  static void sfx(MyStoreGame g, String kind) {
    if (g.isSoundOn) DeviceInput.tone(kind);
  }

  static void say(MyStoreGame g, String text) {
    if (g.isReadAloudOn) DeviceInput.speak(text);
  }

  static void quiet() => DeviceInput.stopSpeak();
}
