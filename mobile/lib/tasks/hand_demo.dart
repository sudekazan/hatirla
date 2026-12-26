import 'dart:async';

import 'package:material_ui/material_ui.dart';

/// El gösteriminin bir adımı: [scene] görevin küçültülmüş ekranıdır; el
/// [hand] konumuna kayar ve [press] ise orada dokunur.
class DemoStep {
  const DemoStep({
    required this.scene,
    this.hand,
    this.press = false,
    required this.duration,
  });

  final Widget scene;

  /// Elin konumu; `null` ise el gösterilmez.
  final Alignment? hand;
  final bool press;
  final Duration duration;
}

/// Elin bir konumdan ötekine kayma süresi.
const Duration handMove = Duration(milliseconds: 600);

/// Adımları bir kez oynatır ve son adımda durur. Baştan oynatmak için yeni
/// bir `key` verilir. Bu hareket yalnızca anlatımdadır; görev ekranlarında
/// animasyon yoktur.
class HandDemo extends StatefulWidget {
  const HandDemo({super.key, required this.steps});

  final List<DemoStep> steps;

  @override
  State<HandDemo> createState() => _HandDemoState();
}

class _HandDemoState extends State<HandDemo> {
  int _i = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _schedule();
  }

  void _schedule() {
    if (_i >= widget.steps.length - 1) return;
    _timer = Timer(widget.steps[_i].duration, () {
      if (!mounted) return;
      setState(() => _i++);
      _schedule();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final step = widget.steps[_i];
    final color = Theme.of(context).colorScheme.onSurface;
    return ExcludeSemantics(
      child: Container(
        key: const Key('hand-demo'),
        decoration: BoxDecoration(
          border: Border.all(color: color, width: 2),
          borderRadius: BorderRadius.circular(12),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: [
            Positioned.fill(child: step.scene),
            if (step.hand != null)
              AnimatedAlign(
                alignment: step.hand!,
                duration: handMove,
                curve: Curves.easeInOut,
                child: _Hand(press: step.press, color: color),
              ),
          ],
        ),
      ),
    );
  }
}

class _Hand extends StatelessWidget {
  const _Hand({required this.press, required this.color});

  final bool press;
  final Color color;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: 64,
    height: 64,
    child: Stack(
      alignment: Alignment.topCenter,
      children: [
        if (press)
          Container(
            key: const Key('hand-press'),
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: color, width: 3),
            ),
          ),
        Positioned(
          top: 12,
          child: Icon(Icons.touch_app, size: 48, color: color),
        ),
      ],
    ),
  );
}
