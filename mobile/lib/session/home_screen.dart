import 'dart:async';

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

  bool _shown = false;
  bool _cuePending = false;
  bool _startLocked = false;
  Timer? _startUnlock;

  /// Ana ekran üstünde bir oturum açıkken ses çalınmaz; ekran yeniden
  /// görünür olduğunda bekleyen ses çalınır.
  bool get _visible => ModalRoute.of(context)?.isCurrent ?? true;

  void _cueIfVisible() {
    if (_visible) {
      _cuePending = false;
      widget.cues.play(_cue);
    } else {
      _cuePending = true;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_shown) {
      _shown = true;
      _cueIfVisible();
    } else if (_cuePending && _visible) {
      _cueIfVisible();
    }
  }

  @override
  void didUpdateWidget(HomeScreen old) {
    super.didUpdateWidget(old);
    if (old.state.runtimeType != widget.state.runtimeType) _cueIfVisible();
  }

  @override
  void dispose() {
    _startUnlock?.cancel();
    super.dispose();
  }

  /// Titreyen elle çift dokunma iki oturum açmasın.
  void _start() {
    if (_startLocked) return;
    _startLocked = true;
    _startUnlock = Timer(
      const Duration(seconds: 1),
      () => _startLocked = false,
    );
    widget.onStart();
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
                        onPressed: _start,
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
