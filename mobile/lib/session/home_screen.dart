import 'package:material_ui/material_ui.dart';

import '../audio/cue_player.dart';
import '../audio/cues.dart';
import '../protocol/protocol.dart';
import 'widgets.dart';

/// Ana ekran: 14 nokta ve tek büyük başla düğmesi.
class HomeScreen extends StatefulWidget {
  const HomeScreen({
    super.key,
    required this.state,
    required this.dotsDone,
    required this.cues,
    required this.onStart,
    required this.onUnlock,
  });

  final ProtocolState state;
  final int dotsDone;
  final CuePlayer cues;
  final VoidCallback onStart;
  final VoidCallback onUnlock;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  bool get _canStart =>
      widget.state is StartSession || widget.state is ResumeSession;
  Cue get _cue => _canStart ? Cue.homeStart : Cue.doneToday;

  @override
  void initState() {
    super.initState();
    widget.cues.play(_cue);
  }

  @override
  void didUpdateWidget(HomeScreen old) {
    super.didUpdateWidget(old);
    if (old.state.runtimeType != widget.state.runtimeType) {
      widget.cues.play(_cue);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 88, 24, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DotsRow(done: widget.dotsDone),
                  const Spacer(),
                  if (_canStart)
                    SizedBox(
                      height: 200,
                      child: FilledButton(
                        key: const Key('start'),
                        onPressed: widget.onStart,
                        style: FilledButton.styleFrom(
                          shape: const CircleBorder(),
                        ),
                        child: const Icon(
                          Icons.play_arrow_rounded,
                          size: 140,
                          semanticLabel: 'Başla',
                        ),
                      ),
                    )
                  else
                    Icon(
                      Icons.check_circle_outline,
                      size: 160,
                      color: scheme.primary,
                      semanticLabel: 'Bugün tamam',
                    ),
                  const Spacer(),
                  SizedBox(
                    height: 80,
                    child: OutlinedButton(
                      key: const Key('replay'),
                      onPressed: () => widget.cues.play(_cue),
                      child: const Icon(
                        Icons.volume_up,
                        size: 48,
                        semanticLabel: 'Tekrar dinle',
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Positioned(
              top: 0,
              right: 0,
              child: HiddenCorner(onUnlock: widget.onUnlock),
            ),
          ],
        ),
      ),
    );
  }
}
