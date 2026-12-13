import 'package:audioplayers/audioplayers.dart';

import 'cues.dart';

abstract interface class CuePlayer {
  Future<void> play(Cue cue);
  Future<void> stop();
}

/// Uygulamadaki ses dosyalarını çalar; yeni ses öncekini keser.
class AssetCuePlayer implements CuePlayer {
  AssetCuePlayer([AudioPlayer? player]) : _player = player ?? AudioPlayer();

  final AudioPlayer _player;

  @override
  Future<void> play(Cue cue) async {
    await _player.stop();
    await _player.play(AssetSource(cue.assetPath));
  }

  @override
  Future<void> stop() => _player.stop();
}

/// Testler için: çalınan sesleri sırayla kaydeder.
class RecordingCuePlayer implements CuePlayer {
  final List<Cue> played = [];
  int stops = 0;

  @override
  Future<void> play(Cue cue) async => played.add(cue);

  @override
  Future<void> stop() async => stops++;
}
