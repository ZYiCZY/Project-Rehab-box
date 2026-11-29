// 【負責人：張芷瑜（共用檔案，大家都可以改，改之前在群組說一聲）】
// 新增：手機感測器（傾斜、麥克風）。網頁版用瀏覽器 API，App 版（Android／iPhone）用手機原生的感測器。
export 'package:mystore/core/device_input_app.dart' if (dart.library.js_interop) 'package:mystore/core/device_input_web.dart';
