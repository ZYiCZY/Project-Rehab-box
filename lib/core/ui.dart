// 【負責人：張芷瑜（共用檔案，大家都可以改，改之前在群組說一聲）】
// 新增：四大模組共用的介面元件（顏色沿用原本柑仔店的設計）
import 'package:flutter/material.dart';
import 'package:mystore/main_game.dart';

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
  const BigBtn(this.g, this.label, {super.key, this.onTap, this.primary = false, this.width = 300, this.height = 76, this.size = 30});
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
              border: Border.all(color: primary ? C.accent : C.border, width: 3),
              boxShadow: [BoxShadow(color: primary ? const Color(0xFF7E3209) : C.border, offset: const Offset(0, 5))],
            ),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            // 字太長時自動縮小，不會超出按鈕
            child: FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1, style: ts(g, size, w: FontWeight.w700, color: primary ? C.card : C.text))),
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
  const TopBar(this.g, this.title, {super.key, this.sub, required this.onHome});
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
        final s = (c.maxWidth / 1000 < c.maxHeight / 625) ? c.maxWidth / 1000 : c.maxHeight / 625;
        return Center(child: Transform.scale(scale: s, child: Material(type: MaterialType.transparency, child: child)));
      }),
    );

/// 手機直拿時，提醒把手機橫過來
class LandscapeGuard extends StatelessWidget {
  final Widget child;
  const LandscapeGuard({super.key, required this.child});
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (ctx, c) {
        if (c.maxHeight <= c.maxWidth * 1.05) return child;
        return Container(
          color: C.wall,
          alignment: Alignment.center,
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.screen_rotation, size: 96, color: C.accent),
            const SizedBox(height: 24),
            Text('請把手機橫過來', textAlign: TextAlign.center, style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w900, color: C.text, fontFamily: 'Noto Sans TC', decoration: TextDecoration.none)),
            const SizedBox(height: 12),
            Text('橫著拿，字和按鈕會比較大', textAlign: TextAlign.center, style: const TextStyle(fontSize: 22, color: C.muted, fontFamily: 'Noto Sans TC', decoration: TextDecoration.none)),
          ]),
        );
      });
}
