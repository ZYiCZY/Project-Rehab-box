import 'dart:async';

import 'package:clock/clock.dart';

/// Monotonic active time. Each game owns its clock and its pending delays.
class ActivityClock {
  ActivityClock({this.onPaused});
  final void Function(bool)? onPaused;

  // 用 clock.stopwatch()：正式執行等同 Stopwatch；測試時跟著假時間走，才能驗證遊戲節奏。
  final _watch = clock.stopwatch()..start();
  final _origin = clock.now();
  final _pending = <_Delay>{};
  bool get paused => !_watch.isRunning;
  DateTime get now => _origin.add(_watch.elapsed);
  bool disposed = false;

  Future<void> wait(Duration duration, [void Function()? action]) {
    final task = _Delay(_watch.elapsed + duration, action);
    _pending.add(task);
    if (!paused) _schedule(task);
    return task.done.future;
  }

  void _schedule(_Delay task) {
    task.timer = Timer(task.due - _watch.elapsed, () {
      _pending.remove(task);
      task.done.complete();
      task.action?.call();
    });
  }

  void pause() {
    if (paused) return;
    _watch.stop();
    onPaused?.call(true);
    for (final task in _pending) {
      task.timer?.cancel();
    }
  }

  void resume() {
    if (disposed || !paused) return;
    _watch.start();
    onPaused?.call(false);
    _pending.forEach(_schedule);
  }

  void dispose() {
    disposed = true;
    pause();
    _pending.clear();
  }
}

class _Delay {
  _Delay(this.due, this.action);
  final Duration due;
  final void Function()? action;
  final done = Completer<void>();
  Timer? timer;
}
