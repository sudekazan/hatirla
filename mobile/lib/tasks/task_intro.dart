import 'package:material_ui/material_ui.dart';

import '../audio/cue_player.dart';
import '../audio/cues.dart';
import 'hand_demo.dart';

/// Görev giriş ekranı: büyük simge ya da (oturum 0 ve 1'de) el gösterimi,
/// tekrar dinle ve büyük Başla düğmesi. Açılınca [cue] çalar.
class TaskIntro extends StatefulWidget {
  const TaskIntro({
    super.key,
    required this.icon,
    required this.cue,
    required this.cues,
    required this.onStart,
    this.demo,
  });

  final IconData icon;
  final Cue cue;
  final CuePlayer cues;
  final VoidCallback onStart;
  final List<DemoStep>? demo;

  @override
  State<TaskIntro> createState() => _TaskIntroState();
}

class _TaskIntroState extends State<TaskIntro> {
  int _replays = 0;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    widget.cues.play(widget.cue);
  }

  void _replay() {
    widget.cues.play(widget.cue);
    setState(() => _replays++);
  }

  void _start() {
    if (_started) return;
    _started = true;
    widget.onStart();
  }

  @override
  Widget build(BuildContext context) {
    final demo = widget.demo;
    final buttons = [
      SizedBox(
        width: 72,
        height: 72,
        child: IconButton.outlined(
          key: const Key('task-replay'),
          onPressed: _replay,
          icon: const Icon(
            Icons.volume_up,
            size: 40,
            semanticLabel: 'Tekrar dinle',
          ),
        ),
      ),
      SizedBox(
        width: demo == null ? 160 : 120,
        height: demo == null ? 160 : 120,
        child: FilledButton(
          key: const Key('task-start'),
          onPressed: _start,
          style: FilledButton.styleFrom(shape: const CircleBorder()),
          child: Icon(
            Icons.play_arrow_rounded,
            size: demo == null ? 110 : 84,
            semanticLabel: 'Başla',
          ),
        ),
      ),
    ];
    if (demo == null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              widget.icon,
              size: 120,
              color: Theme.of(context).colorScheme.onSurface,
            ),
            const SizedBox(height: 24),
            buttons[0],
            const SizedBox(height: 24),
            buttons[1],
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Expanded(
            child: Center(
              child: AspectRatio(
                aspectRatio: 3 / 4,
                child: HandDemo(key: ValueKey(_replays), steps: demo),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: buttons,
          ),
        ],
      ),
    );
  }
}
