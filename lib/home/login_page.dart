// 【負責人：張芷瑜】
// 登入（不用帳號密碼）
// 設計依據：A25 Grindrod 2018、A26 Gupta 2026——長者不用帳號密碼。
//
// 流程：
// - 一台平板可以給好幾位長者用（長照中心常見）：打開先看到「誰要練習？」，長者點自己的頭像就進去。
// - 第一次使用可自行設定，也可請家人或照顧者協助：怎麼稱呼 → 選頭像 → 系統自動產生 4 碼編號。
// - 名字和頭像只存在這台裝置；研究紀錄只用編號對照，不用真名。
import 'package:flutter/material.dart';
import 'package:mystore/main_game.dart';
import 'package:mystore/core/hub_store.dart';
import 'package:mystore/core/feel.dart';
import 'package:mystore/core/ui.dart';
import 'package:mystore/core/avatar_images.dart';
import 'package:mystore/home/family_page.dart';

// 頭像男女分開：姐姐/阿姨只看女生頭像，哥哥/叔叔只看男生頭像
// 懷舊手繪水彩頭像（50-65 樂齡，年輕一點）：叔叔/阿姨各四張
const faceOptions = [
  ('lib/assets/images/avatar_2.png', '阿姨'),
  ('lib/assets/images/avatar_1.png', '叔叔'),
  ('lib/assets/images/avatar_4.png', '姐姐'),
  ('lib/assets/images/avatar_3.png', '哥哥'),
  ('lib/assets/images/avatar_6.png', '阿姨'),
  ('lib/assets/images/avatar_5.png', '叔叔'),
  ('lib/assets/images/avatar_8.png', '姐姐'),
  ('lib/assets/images/avatar_7.png', '哥哥'),
];
const faces = ['lib/assets/images/avatar_2.png', 'lib/assets/images/avatar_1.png'];
const _genericNames = ['姐姐', '哥哥', '阿姨', '叔叔'];

class LoginPage extends StatefulWidget {
  final MyStoreGame game;
  const LoginPage({super.key, required this.game});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final ctrl = TextEditingController();
  String phase = 'loading'; // who（選人）/ name / face / done
  String name = '';

  @override
  void initState() {
    super.initState();
    HubStore.loadProfiles().then((_) {
      if (!mounted) return;
      setState(() => phase = HubStore.profiles.isEmpty ? 'name' : 'who');
      if (phase == 'who') Feel.say(widget.game, '誰要練習呢？點自己的頭像');
    });
  }

  @override
  void dispose() {
    ctrl.dispose();
    super.dispose();
  }

  void goHome() {
    widget.game.overlays.clear();
    widget.game.overlays.add('HubMenu');
  }

  int page = 0;
  bool choosing = false;

  Future<void> pick(String id) async {
    if (choosing) return;
    choosing = true;
    try {
      await HubStore.use(id);
      if (mounted) goHome();
    } finally {
      choosing = false;
    }
  }

  void setName(String n) {
    if (n.trim().isEmpty) return;
    setState(() {
      name = n.trim();
      phase = 'face';
    });
  }

  Future<void> setFace(String f, String label) async {
    if (choosing) return;
    choosing = true;
    try {
      // 稱呼以使用者自己選的為準，頭像只是圖片，不覆蓋（選阿姨就叫阿姨）
      await HubStore.addProfile(name, f);
      if (mounted) setState(() => phase = 'done');
    } finally {
      choosing = false;
    }
  }

  Widget faceCard(String face, String label, String? sub, VoidCallback onTap, {double w = 190}) {
    final g = widget.game;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: w,
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: C.card,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: C.border, width: 3),
          boxShadow: const [BoxShadow(color: C.border, offset: Offset(0, 5))],
        ),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          avatarImage(face, height: 120),
          FittedBox(fit: BoxFit.scaleDown, child: Text(label, style: ts(g, 30, w: FontWeight.w900))),
          if (sub != null) Text(sub, style: ts(g, 18, color: C.muted)),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final g = widget.game;
    Widget body;
    switch (phase) {
      case 'who':
        final list = HubStore.profiles;
        const perPage = 4;
        final pages = (list.length / perPage).ceil();
        final index = page.clamp(0, pages > 0 ? pages - 1 : 0);
        body = Column(mainAxisSize: MainAxisSize.min, children: [
          Text('誰要練習呢？', style: ts(g, 42, w: FontWeight.w900, serif: true)),
          Text('點自己的頭像', style: ts(g, 24, color: C.muted)),
          const SizedBox(height: 16),
          SizedBox(
            height: 236,
            child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              for (final p in list.skip(index * perPage).take(perPage))
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
                  child: faceCard(p['face'] ?? faces[0], p['name'] ?? '', '編號 ${p['id']}', () => pick(p['id']), w: 184),
                ),
            ]),
          ),
          if (pages > 1)
            Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
              BigBtn(g, '上一頁', width: 190, height: 62, size: 26,
                onTap: index == 0 ? null : () => setState(() => page = index - 1)),
              Text('第 ${index + 1}／$pages 頁', style: ts(g, 24)),
              BigBtn(g, '下一頁', width: 190, height: 62, size: 26,
                onTap: index + 1 >= pages ? null : () => setState(() => page = index + 1)),
            ]),
          const SizedBox(height: 12),
          TextButton(
            onPressed: () => setState(() {
              ctrl.clear();
              phase = 'name';
            }),
            child: Text('＋ 新增使用者', style: ts(g, 22, w: FontWeight.w700, color: C.accent)),
          ),
          TextButton(
            onPressed: () => canvasDialog(context, SizedBox(width: 640, child: ManageElders(g: g, inDialog: true))).then((_) {
              if (!mounted) return;
              setState(() => phase = HubStore.profiles.isEmpty ? 'name' : 'who');
            }),
            child: Text('管理長者（刪除、重設）', style: ts(g, 18, color: C.muted)),
          ),
        ]);
        break;
      case 'name':
        body = Column(mainAxisSize: MainAxisSize.min, children: [
          Text('歡迎來到巷口健仔店', style: ts(g, 40, w: FontWeight.w900, serif: true)),
          Text('第一次設定（1／2）・需要時可請家人協助', style: ts(g, 20, color: C.muted)),
          const SizedBox(height: 10),
          Text('您想用什麼名字？可以輸入暱稱或點選稱呼', style: ts(g, 28, w: FontWeight.w700)),
          const SizedBox(height: 14),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            // 點一下只是「選」（填進下面的框框），按「下一步」才會往下，比較不會點錯
            for (final n in _genericNames)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 5),
                child: BigBtn(g, ctrl.text == n ? '✓ $n' : n, primary: ctrl.text == n, width: 122, onTap: () => setState(() => ctrl.text = n)),
              ),
          ]),
          const SizedBox(height: 14),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            SizedBox(
              width: 360,
              child: TextField(
                controller: ctrl,
                style: ts(g, 26),
                textAlign: TextAlign.center,
                decoration: InputDecoration(hintText: '或輸入暱稱：例如 小林', filled: true, fillColor: C.card, border: OutlineInputBorder(borderRadius: BorderRadius.circular(18))),
                onChanged: (_) => setState(() {}),
                onSubmitted: setName,
              ),
            ),
            const SizedBox(width: 14),
            BigBtn(g, '下一步', primary: true, width: 170, onTap: ctrl.text.trim().isEmpty ? null : () => setName(ctrl.text)),
          ]),
          if (HubStore.profiles.isNotEmpty) TextButton(onPressed: () => setState(() => phase = 'who'), child: Text('‹ 回到選人', style: ts(g, 20, color: C.muted))),
        ]);
        break;
      case 'face':
        body = Column(mainAxisSize: MainAxisSize.min, children: [
          Text('$name，選一個頭像', style: ts(g, 38, w: FontWeight.w900, serif: true)),
          Text('之後點這個頭像就能進來（2／2）', style: ts(g, 20, color: C.muted)),
          const SizedBox(height: 18),
          Wrap(alignment: WrapAlignment.center, spacing: 14, runSpacing: 12, children: [
            for (final (f, label) in faceOptions.where((o) => (name == '姐姐' || name == '阿姨') ? (o.$2 == '姐姐' || o.$2 == '阿姨') : (name == '哥哥' || name == '叔叔') ? (o.$2 == '哥哥' || o.$2 == '叔叔') : true))
              faceCard(f, label, null, () => setFace(f, label), w: 150),
          ]),
          TextButton(onPressed: () => setState(() => phase = 'name'), child: Text('‹ 上一步', style: ts(g, 20, color: C.muted))),
        ]);
        break;
      case 'done':
        body = Column(mainAxisSize: MainAxisSize.min, children: [
          avatarImage(HubStore.profileFace ?? faces[0], height: 100),
          Text('${HubStore.profileName}，設定好了！', style: ts(g, 34, w: FontWeight.w900, serif: true)),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 6),
            decoration: BoxDecoration(color: C.warnBg, borderRadius: BorderRadius.circular(16)),
            child: Text('編號：${HubStore.profileId}', style: ts(g, 28, w: FontWeight.w900, color: C.accent)),
          ),
          const SizedBox(height: 10),
          Text('選一位陪您練習（點一下聽聽聲音）：', style: ts(g, 22, w: FontWeight.w700)),
          const SizedBox(height: 8),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            avatarImage('lib/assets/images/companion_boy_happy.png', height: 84),
            const SizedBox(width: 70),
            avatarImage('lib/assets/images/companion_girl_happy.png', height: 84),
          ]),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            BigBtn(g, '孫子（男聲）', primary: !HubStore.isGirlCompanion, width: 220, height: 64, size: 24, onTap: () {
              setState(() => HubStore.companion = 'boy');
              HubStore.save();
              Feel.say(g, '您好！我是孫子，今天我來陪您一起練習喔！');
            }),
            const SizedBox(width: 16),
            BigBtn(g, '孫女（女聲）', primary: HubStore.isGirlCompanion, width: 220, height: 64, size: 24, onTap: () {
              setState(() => HubStore.companion = 'girl');
              HubStore.save();
              Feel.say(g, '您好！我是孫女，今天我來陪您一起練習喔！');
            }),
          ]),
          const SizedBox(height: 14),
          BigBtn(g, '開始', primary: true, width: 260, height: 68, onTap: goHome),
        ]);
        break;
      default:
        body = const SizedBox.shrink();
    }
    return Scene(
      bg: 'lib/assets/images/photo_alley.jpg',
      veil: .65, // 背景淡一點，前景的頭像卡片才清楚（Figma 規格：柔化遮罩 70%）
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Center(
          child: Panel(
            padding: const EdgeInsets.fromLTRB(30, 22, 30, 18),
            child: SizedBox(
              width: 820,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 545),
                child: SingleChildScrollView(child: body),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
