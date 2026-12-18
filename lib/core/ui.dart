// 【負責人：張芷瑜（共用檔案，大家都可以改，改之前在群組說一聲）】
// 新增：四大模組共用的介面元件（顏色沿用原本柑仔店的設計）
import 'package:flutter/material.dart';
import 'package:mystore/core/avatar_images.dart';
import 'activity_clock.dart';
export 'activity_clock.dart';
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
const _serif = 'Noto Sans TC'; // 原 Noto Serif TC 未內嵌，引擎會另外下載且字形不穩；先統一用內嵌繁中字型

TextStyle ts(MyStoreGame g, double size, {FontWeight w = FontWeight.w500, Color color = C.text, bool serif = false}) =>
    TextStyle(fontSize: g.isLargeFont ? size * 1.15 : size, fontWeight: w, color: color, fontFamily: serif ? _serif : _sans, fontFamilyFallback: const ['Noto Sans TC', 'PingFang TC', 'Microsoft JhengHei'], height: 1.35);

/// 1000×625 的固定畫布，和原本畫面一樣用 FittedBox 縮放。
/// 先扣掉 SafeArea（瀏海／底部手勢條）再加一圈邊距，整個畫布才保證
/// 完整落在可視範圍內，底部按鈕不會被切掉一半、點不到。
class Scene extends StatelessWidget {
  final Widget child;
  final String? bg;
  final double veil;
  const Scene({super.key, required this.child, this.bg = 'lib/assets/images/background_0.jpg', this.veil = .55});
  @override
  Widget build(BuildContext context) => SizedBox.expand(
        child: Container(
          color: C.wall,
          child: SafeArea(
            minimum: const EdgeInsets.all(10),
            child: Center(
              child: FittedBox(
                fit: BoxFit.contain,
                child: SizedBox(
                  width: 1000,
                  height: 625,
                  child: Stack(children: [
                    if (bg != null) Positioned.fill(child: avatarImage(bg!, fit: BoxFit.cover)),
                    Positioned.fill(child: Container(color: C.card.withValues(alpha: veil))),
                    Positioned.fill(child: child),
                  ]),
                ),
              ),
            ),
          ),
        ),
      );
}

/// 大按鈕：至少 76 高、粗字、底下有立體陰影（和原本按鈕一樣）
class BigBtn extends StatefulWidget {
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
  State<BigBtn> createState() => _BigBtnState();
}

class _BigBtnState extends State<BigBtn> {
  bool _down = false;
  @override
  Widget build(BuildContext context) {
    final g = widget.g, label = widget.label, onTap = widget.onTap, primary = widget.primary, quiet = widget.quiet, width = widget.width, height = widget.height, size = widget.size;
    return GestureDetector(
        onTap: onTap,
        onTapDown: (_) => setState(() => _down = true),
        onTapUp: (_) => setState(() => _down = false),
        onTapCancel: () => setState(() => _down = false),
        child: Opacity(
          opacity: onTap == null ? .45 : 1,
          child: Transform.translate(offset: Offset(0, _down ? 5 : 0), child: Container(
            width: width,
            height: height,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: primary ? C.accent : C.card,
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: primary ? C.accent : (quiet ? C.muted.withValues(alpha: .6) : C.border), width: quiet ? 2 : 3),
              boxShadow: quiet ? null : [BoxShadow(color: primary ? const Color(0xFF7E3209) : C.border, offset: Offset(0, _down ? 1 : 6)), const BoxShadow(color: Color(0x33000000), offset: Offset(0, 3), blurRadius: 6)],
            ),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            // 字太長時自動縮小，不會超出按鈕
            child: FittedBox(fit: BoxFit.scaleDown, child: Text(label, maxLines: 1, style: ts(g, size, w: FontWeight.w700, color: primary ? C.card : (quiet ? C.muted : C.text)))),
          )),
        ),
    );
  }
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
  final ActivityClock? clock;
  final VoidCallback? onPause;
  const TopBar(this.g, this.title, {super.key, this.sub, required this.onHome, this.howTo, this.howToKey, this.clock, this.onPause});
  @override
  Widget build(BuildContext context) => Positioned(
        left: 24,
        right: 24,
        top: 14,
        child: Row(children: [
          Expanded(child: Align(alignment: Alignment.centerLeft, child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Panel(padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(title, style: ts(g, 30, w: FontWeight.w800, serif: true)),
                if (sub != null) ...[const SizedBox(width: 12), Text(sub!, style: ts(g, 22, w: FontWeight.w700, color: C.accent))],
              ]),
            ),
          ))),
          const SizedBox(width: 10),
          if (howTo != null) ...[
            HowToBtn(g, howToKey ?? title, title, howTo!, clock: clock, onPause: onPause),
            const SizedBox(width: 12),
          ],
          if (clock != null)
            BigBtn(g, '休息一下', width: 174, height: 66, size: 26,
              onTap: () => restDialog(context, g, clock!, onHome, onPause))
          else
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
  const Talk(this.g, this.text, {super.key, this.face = '', this.color = C.card, this.cue});
  final String? cue;
  String get _cue => cue ?? (RegExp(r'答對|太棒|好厲害|成功|完成了|全部選對|做得好').hasMatch(text) ? 'celebrate' : RegExp(r'沒關係|不要緊|再試|差一點|慢慢來|休息').hasMatch(text) ? 'comfort' : RegExp(r'想一想|提示|怎麼|哪一|記得嗎').hasMatch(text) ? 'thinking' : 'happy');
  @override
  Widget build(BuildContext context) => Panel(
        color: color,
        padding: const EdgeInsets.fromLTRB(14, 8, 22, 8),
        child: Row(children: [
          Column(mainAxisSize: MainAxisSize.min, children: [
            (face.isEmpty || face.contains('companion_')) ? Companion(height: 52, cue: _cue) : avatarImage(face, height: 52),
            if (face.isEmpty || face.contains('companion_')) Text(HubStore.companionLabel, style: ts(g, 14, w: FontWeight.w900, color: C.accent)),
          ]),
          const SizedBox(width: 12),
          Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: SizedBox(width: 760, child: Text(text, style: ts(g, 26, w: FontWeight.w700))))),
        ]),
      );
}

/// 跳出視窗：跟遊戲畫面一起縮放（不會因為手機尺寸不同而爆字）
Future<void> canvasDialog(BuildContext context, Widget child) => showDialog(
      context: context,
      builder: (_) => SafeArea(
        minimum: const EdgeInsets.all(10),
        child: Center(
          // 先用 1000×625 畫布排好，再整塊 contain 縮進可視範圍（跟遊戲畫面一樣）；
          // 內容比畫布高（例如大字體）時在框內捲動，底部按鈕不會被切出畫面外。
          child: FittedBox(
            fit: BoxFit.contain,
            child: SizedBox(
              width: 1000,
              height: 625,
              child: Center(
                child: Material(
                  type: MaterialType.transparency,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 960, maxHeight: 585),
                    child: SingleChildScrollView(child: child),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

/// 手機直拿時，提醒把手機橫過來
class LandscapeGuard extends StatelessWidget {
  final Widget child;
  const LandscapeGuard({super.key, required this.child});
  // 永遠橫式：手機直拿時，把整個畫面轉 90 度，看起來還是橫的，不會跳到直式版面。
  // 明確給子畫面交換過的寬高，旋轉後才剛好填滿、不會超出底部。
  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (ctx, c) {
        if (!c.maxWidth.isFinite || !c.maxHeight.isFinite || c.maxHeight <= c.maxWidth) return child;
        return RotatedBox(
          quarterTurns: 1,
          child: SizedBox(width: c.maxHeight, height: c.maxWidth, child: child),
        );
      });
}


/// 每個遊戲的「怎麼玩？」：孫子用三句話說明，並唸出來（12/7 新增）
/// 第一次玩（每位長者各自記）會自動跳出來；之後按右上角「怎麼玩？」可以再看。
Future<void> showHowTo(BuildContext context, MyStoreGame g, String title, List<String> steps) {
  final spoken = steps.asMap().entries.map((e) => '第${e.key + 1}，${e.value}').join();
  Feel.say(g, spoken);
  return canvasDialog(
    context,
    Panel(
      padding: const EdgeInsets.fromLTRB(28, 18, 28, 22),
      child: SizedBox(
        width: 760,
        height: 520,
        child: Column(children: [
          Row(children: [
            const Companion(height: 120, cue: 'hint'),
            const SizedBox(width: 16),
            Expanded(child: Text('怎麼玩：$title', style: ts(g, 36, w: FontWeight.w900, serif: true))),
          ]),
          const SizedBox(height: 8),
          // 步驟區自己捲動，下面的按鈕固定在框內底部，不會被推出畫面
          Expanded(
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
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
              ]),
            ),
          ),
          const SizedBox(height: 12),
          Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
          if (g.isReadAloudOn) BigBtn(g, '再聽一次', width: 260, onTap: () => Feel.say(g, spoken)),
          BigBtn(g, '我知道了', primary: true, width: 300, onTap: () {
            Feel.quiet();
            Navigator.of(context).pop();
          }),]),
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
  final ActivityClock? clock;
  final VoidCallback? onPause;
  const HowToBtn(this.g, this.gameKey, this.title, this.steps, {super.key, this.clock, this.onPause});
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
        if (mounted) _help();
      });
    }
  }

  Future<void> _help() async {
    final clock = widget.clock;
    if (clock?.paused == true) return;
    clock?.pause();
    widget.onPause?.call();
    try {
      await showHowTo(context, widget.g, widget.title, widget.steps);
    } finally {
      Feel.quiet();
      clock?.resume();
    }
  }

  @override
  Widget build(BuildContext context) => BigBtn(widget.g, '怎麼玩？', quiet: true, width: 150, height: 62, size: 24, onTap: () => _help());
}

Future<void> restDialog(BuildContext context, MyStoreGame game, ActivityClock clock,
    VoidCallback exit, VoidCallback? onPause,
    {String resume = '繼續玩', String leave = '回首頁', String? note}) async {
  if (clock.paused) return;
  clock.pause();
  onPause?.call();
  Feel.quiet();
  var leaving = false;
  await canvasDialog(context, Builder(builder: (ctx) => Panel(
    child: SizedBox(width: 750, child: Column(mainAxisSize: MainAxisSize.min, children: [
      const Companion(height: 130),
      Text('休息一下', style: ts(game, 36, w: FontWeight.w900)),
      Text('準備好了再繼續，我在這裡等您。', style: ts(game, 28)),
      Text(note ?? '回首頁後，這一局不會計入完成紀錄。', style: ts(game, 22, color: C.muted)),
      const SizedBox(height: 24),
      Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
        BigBtn(game, resume, primary: true, onTap: () => Navigator.pop(ctx)),
        BigBtn(game, leave, onTap: () { leaving = true; Navigator.pop(ctx); }),
      ]),
    ])),
  )));
  if (!context.mounted || clock.disposed) return;
  if (leaving) {
    exit();
  } else {
    clock.resume();
  }
}

/// 陪練只在出現或表情改變時做短動作，保留原畫比例，不持續搖晃。
class Companion extends StatefulWidget {
  final double height;
  final String cue;

  const Companion({super.key, required this.height, this.cue = 'idle'});

  @override
  State<Companion> createState() => _CompanionState();
}

enum _CompanionMotion { idle, wave, celebrate, comfort, thinking }

class _CompanionState extends State<Companion>
    with SingleTickerProviderStateMixin {
  late final AnimationController _motion = AnimationController(vsync: this);
  bool? _reduceMotion;

  static _CompanionMotion _kind(String cue) => switch (cue) {
    'cheer' || 'celebrate' => _CompanionMotion.celebrate,
    'hint' || 'thinking' => _CompanionMotion.thinking,
    'comfort' => _CompanionMotion.comfort,
    'wave' => _CompanionMotion.wave,
    _ => _CompanionMotion.idle,
  };

  void _play() {
    _motion.duration = switch (_kind(widget.cue)) {
      _CompanionMotion.idle => const Duration(milliseconds: 1800),
      _CompanionMotion.wave => const Duration(milliseconds: 820),
      _CompanionMotion.celebrate => const Duration(milliseconds: 620),
      _CompanionMotion.comfort => const Duration(milliseconds: 920),
      _CompanionMotion.thinking => const Duration(milliseconds: 1100),
    };
    _motion.forward(from: 0);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    if (_reduceMotion == reduceMotion) return;
    _reduceMotion = reduceMotion;
    if (reduceMotion) {
      _motion.value = 0;
    } else {
      _play();
    }
  }

  @override
  void didUpdateWidget(covariant Companion oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_reduceMotion != true && _kind(oldWidget.cue) != _kind(widget.cue)) {
      _play();
    }
  }

  @override
  void dispose() {
    _motion.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final kind = _kind(widget.cue);
    final expression = switch (kind) {
      _CompanionMotion.celebrate => 'celebrate',
      _CompanionMotion.comfort => 'comfort',
      _CompanionMotion.thinking => 'thinking',
      _ => 'happy',
    };
    final artwork = avatarImage(
      HubStore.companionExpr(expression),
      height: widget.height,
      semanticLabel: '陪練${HubStore.companionLabel}',
    );
    if (_reduceMotion == true) return artwork;

    return AnimatedBuilder(
      animation: _motion,
      child: artwork,
      builder: (_, child) {
        final t = _motion.value;
        final blend = Curves.easeInOutSine.transform(
          t < .5 ? t * 2 : (1 - t) * 2,
        );
        final (lift, tilt) = switch (kind) {
          _CompanionMotion.idle => (.012, 0.0),
          _CompanionMotion.wave => (.022, .033),
          _CompanionMotion.celebrate => (.038, -.018),
          _CompanionMotion.comfort => (.005, -.022),
          _CompanionMotion.thinking => (.003, .025),
        };
        return Transform.translate(
          offset: Offset(0, -blend * widget.height * lift),
          child: Transform.rotate(
            alignment: Alignment.bottomCenter,
            angle: blend * tilt,
            child: child,
          ),
        );
      },
    );
  }
}

const grocerySteps = ['先看食材的位置，按「我記好了」。','翻開兩張相同的食材，就能配成一對。','找不到可以按「看提示」，跟著亮起的牌點。'];
