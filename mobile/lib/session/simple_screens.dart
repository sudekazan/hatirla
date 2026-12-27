import 'package:material_ui/material_ui.dart';

import '../audio/cue_player.dart';
import '../audio/cues.dart';
import 'widgets.dart';

class _CueScreen extends StatefulWidget {
  const _CueScreen({
    required this.icon,
    required this.cue,
    required this.cues,
    required this.onUnlock,
  });

  final IconData icon;
  final Cue cue;
  final CuePlayer cues;
  final VoidCallback onUnlock;

  @override
  State<_CueScreen> createState() => _CueScreenState();
}

class _CueScreenState extends State<_CueScreen> {
  @override
  void initState() {
    super.initState();
    widget.cues.play(widget.cue);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Stack(
        children: [
          Center(
            child: Semantics(
              button: true,
              child: GestureDetector(
                onTap: () => widget.cues.play(widget.cue),
                child: Icon(
                  widget.icon,
                  size: 200,
                  color: Theme.of(context).colorScheme.primary,
                  semanticLabel: 'Tekrar dinle',
                ),
              ),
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

/// Çalışma bitti (ya da süre doldu / katılımcı ayrıldı).
class ThanksScreen extends StatelessWidget {
  const ThanksScreen({
    super.key,
    required this.cue,
    required this.cues,
    required this.onUnlock,
  });

  final Cue cue;
  final CuePlayer cues;
  final VoidCallback onUnlock;

  @override
  Widget build(BuildContext context) => _CueScreen(
    icon: Icons.favorite,
    cue: cue,
    cues: cues,
    onUnlock: onUnlock,
  );
}

/// Cihaz iptal edildi: araştırmacıyla iletişime geçilmeli.
class RevokedScreen extends StatelessWidget {
  const RevokedScreen({
    super.key,
    required this.cue,
    required this.cues,
    required this.onUnlock,
  });

  final Cue cue;
  final CuePlayer cues;
  final VoidCallback onUnlock;

  @override
  Widget build(BuildContext context) => _CueScreen(
    icon: Icons.phone_in_talk,
    cue: cue,
    cues: cues,
    onUnlock: onUnlock,
  );
}
