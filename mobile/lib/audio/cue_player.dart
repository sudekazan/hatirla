import 'package:audioplayers/audioplayers.dart';

import 'cues.dart';

abstract interface class CuePlayer {
  Future<void> play(Cue cue);
  Future<void> stop();

  /// Alıştırma tonu; konuşmayı kesmez.
  Future<void> playTone(Tone tone);
}

/// Uygulamadaki ses dosyalarını çalar; yeni ses öncekini keser.
class AssetCuePlayer implements CuePlayer {
  AssetCuePlayer([AudioPlayer? player, AudioPlayer? tonePlayer])
    : _player = player ?? AudioPlayer(),
      _tonePlayer = tonePlayer ?? AudioPlayer();

  final AudioPlayer _player;

  /// Tonlar ayrı oynatıcıda çalar, konuşmayı kesmez.
  final AudioPlayer _tonePlayer;

  @override
  Future<void> play(Cue cue) async {
    await _player.stop();
    await _player.play(AssetSource(cue.assetPath));
  }

  @override
  Future<void> stop() => _player.stop();

  @override
  Future<void> playTone(Tone tone) async {
    await _tonePlayer.stop();
    await _tonePlayer.play(AssetSource(tone.assetPath));
  }
}

/// Testler için: çalınan sesleri sırayla kaydeder.
class RecordingCuePlayer implements CuePlayer {
  final List<Cue> played = [];
  final List<Tone> tones = [];
  int stops = 0;

  @override
  Future<void> play(Cue cue) async => played.add(cue);

  @override
  Future<void> stop() async => stops++;

  @override
  Future<void> playTone(Tone tone) async => tones.add(tone);
}
