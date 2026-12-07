// 【負責人：張芷瑜（共用檔案，大家都可以改，改之前在群組說一聲）】
// 新增：四大模組共用的介面元件（顏色沿用原本柑仔店的設計）
import 'package:flutter/material.dart';
import 'package:mystore/main_game.dart';
import 'package:mystore/core/hub_store.dart';
import 'package:mystore/core/feel.dart';

class C {
  static const wall = Color(0xFFEBDAB6);
  static const card = Color(0xFFFFFDF5);
  static const text = Color(0xFF4A3222);
  static const border = Color(0xFF7A5233);
  static const accent = Color(0xFFB84E14);
  static const good = Color(0xFF3F7A4A);
  static const goodBg = Color(0xFFDCEBD3);
  static const warnBg = Color(0xFFF3D5B5);
  static const gold = Color(0xFFE3A72F);
  static const muted = Color(0xFF8A6A50);
  static const water = Color(0xFF5B9BC4);
}

const _sans = 'Noto Sans TC';
const _serif = 'Noto Serif TC';

TextStyle ts(MyStoreGame g, double size, {FontWeight w = FontWeight.w500, Color color = C.text, bool serif = false}) =>
    TextStyle(fontSize: g.isLargeFont ? size * 1.15 : size, fontWeight: w, color: color, fontFamily: serif ? _serif : _sans, height: 1.35);

/// 1000×625 的固定畫布，和原本畫面一樣用 FittedBox 縮放
class Scene extends StatelessWidget {
  final Widget child;
  final String? bg;
  final double veil;
  const Scene({super.key, required this.child, this.bg = 'lib/assets/images/background_0.png', this.veil = .55});
  @override
  Widget build(BuildContext context) => SizedBox.expand(
        child: Container(
          color: C.wall,
          child: FittedBox(
            fit: BoxFit.contain,
            child: SizedBox(
              width: 1000,
              height: 625,
              child: Stack(children: [
                if (bg != null) Positioned.fill(child: Image.asset(bg!, fit: BoxFit.cover)),
                Positioned.fill(child: Container(color: C.card.withValues(alpha: veil))),
                Positioned.fill(child: child),
              ]),
            ),
          ),
        ),
      );
}

/// 大按鈕：至少 76 高、粗字、底下有立體陰影（和原本按鈕一樣）
class BigBtn extends StatelessWidget {
  final MyStoreGame g;
  final String label;
  final VoidCallback? onTap;
  final bool primary;
  final double width;
  final double height;
  final double size;
  /// 次要按鈕：一樣大、一樣好按，但看起來比較淡（沒有立體陰影、字是淺棕色），不會跟主按鈕搶注意力
  final bool quiet;
  const BigBtn(this.g, this.label, {super.key, this.onTap, this.primary = false, this.quiet = false, this.width = 300, this.height = 76, this.size = 30});
  @override
  Widget build(BuildContext context) => GestureDetector(
        onTap: onTap,
        child: Opacity(
          opacity: onTap == null ? .45 : 1,
          child: Container(
            width: width,
            height: height,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: primary ? C.accent : C.card,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: primary ? C.accent : (quiet ? C.muted.withValues(alpha: .6) : C.border), width: quiet ? 2 : 3),
              boxShadow: quiet ? null : [BoxShadow(color: primary ? const Color(0xFF7E3209) : C.border, offset: const Offset(0, 5))],
            ),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            // 字太長時自動縮小，不會超出按鈕
            child: FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1, style: ts(g, size, w: FontWeight.w700, color: primary ? C.card : (quiet ? C.muted : C.text)))),
          ),
        ),
      );
}

class Panel extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final Color color;
  final Color border;
  const Panel({super.key, required this.child, this.padding = const EdgeInsets.all(20), this.color = C.card, this.border = C.border});
  @override
  Widget build(BuildContext context) => Container(
        padding: padding,
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(26), border: Border.all(color: border, width: 3)),
        child: child,
      );
}

/// 頂端列：左邊標題、右邊「回首頁」
class TopBar extends StatelessWidget {
  final MyStoreGame g;
  final String title;
  final String? sub;
  final VoidCallback onHome;
  /// 「怎麼玩？」的步驟（12/7 新增）；有給就在右上角放按鈕，第一次玩會自動跳出來
  final List<String>? howTo;
  final String? howToKey;
  const TopBar(this.g, this.title, {super.key, this.sub, required this.onHome, this.howTo, this.howToKey});
  @override
  Widget build(BuildContext context) => Positioned(
        left: 24,
        right: 24,
        top: 14,
        child: Row(children: [
          Panel(
            padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 8),
            child: Row(children: [
              Text(title, style: ts(g, 30, w: FontWeight.w700, serif: true)),
              if (sub != null) ...[const SizedBox(width: 14), Text(sub!, style: ts(g, 22, w: FontWeight.w700, color: C.accent))],
            ]),
          ),
          const Spacer(),
          if (howTo != null) ...[HowToBtn(g, howToKey ?? title, title, howTo!), const SizedBox(width: 12)],
          BigBtn(g, '回首頁', onTap: onHome, width: 170, height: 62, size: 26),
        ]),
      );
}

/// 孫子說話的對話框
class Talk extends StatelessWidget {
  final MyStoreGame g;
  final String text;
  final String face;
  final Color color;
  const Talk(this.g, this.text, {super.key, this.face = 'lib/assets/images/boy_1.png', this.color = C.card});
  @override
  Widget build(BuildContext context) => Panel(
        color: color,
        padding: const EdgeInsets.fromLTRB(14, 8, 22, 8),
        child: Row(children: [
          Image.asset(face, height: 74),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: ts(g, 26, w: FontWeight.w700))),
        ]),
      );
}

/// 跳出視窗：跟遊戲畫面一起縮放（不會因為手機尺寸不同而爆字）
Future<void> canvasDialog(BuildContext context, Widget child) => showDialog(
      context: context,
      builder: (_) => LayoutBuilder(builder: (ctx, c) {
        // 先用 1000×625 畫布排好，再整塊縮到螢幕大小（跟遊戲畫面一樣），字就不會超出框
        return FittedBox(child: SizedBox(width: 1000, height: 625, child: Center(child: Material(type: MaterialType.transparency, child: child))));
      }),
    );

/// 手機直拿時，提醒把手機橫過來
class LandscapeGuard extends StatelessWidget {
  final Widget child;
  const LandscapeGuard({super.key, required this.child});
  // 永遠橫式：手機直拿時，把整個畫面轉 90 度，看起來還是橫的，不會跳到直式版面
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (ctx, c) {
        if (c.maxHeight <= c.maxWidth) return child;
        return RotatedBox(quarterTurns: 1, child: child);
      });
}


/// 每個遊戲的「怎麼玩？」：孫子用三句話說明，並唸出來（12/7 新增）
/// 第一次玩（每位長者各自記）會自動跳出來；之後按右上角「怎麼玩？」可以再看。
Future<void> showHowTo(BuildContext context, MyStoreGame g, String title, List<String> steps) {
  Feel.say(g, steps.asMap().entries.map((e) => '第${e.key + 1}，${e.value}').join('。'));
  return canvasDialog(
    context,
    Panel(
      padding: const EdgeInsets.fromLTRB(28, 18, 28, 22),
      child: SizedBox(
        width: 760,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            Image.asset('lib/assets/images/boy_1.png', height: 120),
            const SizedBox(width: 16),
            Text('怎麼玩：$title', style: ts(g, 36, w: FontWeight.w900, serif: true)),
          ]),
          const SizedBox(height: 8),
          for (final e in steps.asMap().entries)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  width: 46,
                  height: 46,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(color: C.accent, shape: BoxShape.circle),
                  child: Text('${e.key + 1}', style: ts(g, 26, w: FontWeight.w900, color: C.card)),
                ),
                const SizedBox(width: 14),
                Expanded(child: Text(e.value, style: ts(g, 28, w: FontWeight.w700))),
              ]),
            ),
          const SizedBox(height: 12),
          BigBtn(g, '我知道了', primary: true, width: 300, onTap: () {
            Feel.quiet();
            Navigator.of(context).pop();
          }),
        ]),
      ),
    ),
  );
}

class HowToBtn extends StatefulWidget {
  final MyStoreGame g;
  final String gameKey;
  final String title;
  final List<String> steps;
  const HowToBtn(this.g, this.gameKey, this.title, this.steps, {super.key});
  @override
  State<HowToBtn> createState() => _HowToBtnState();
}

class _HowToBtnState extends State<HowToBtn> {
  @override
  void initState() {
    super.initState();
    if (!HubStore.howtoSeen.contains(widget.gameKey)) {
      HubStore.howtoSeen.add(widget.gameKey);
      HubStore.save();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) showHowTo(context, widget.g, widget.title, widget.steps);
      });
    }
  }

  @override
  Widget build(BuildContext context) => BigBtn(widget.g, '怎麼玩？', quiet: true, width: 150, height: 62, size: 24, onTap: () => showHowTo(context, widget.g, widget.title, widget.steps));
}
