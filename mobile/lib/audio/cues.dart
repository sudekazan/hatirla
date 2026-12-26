/// Sesli yönergeler. Metinleri `assets/audio/metinler.tr.txt` içindedir.
enum Cue {
  homeStart('home_start'),
  doneToday('done_today'),
  qSleep('q_sleep'),
  qFatigue('q_fatigue'),
  qAlone('q_alone'),
  sessionThanks('session_thanks'),
  allDone('all_done'),
  calibIntro('calib_intro'),
  calibDone('calib_done'),
  contactResearcher('contact_researcher'),
  choiceIntro('choice_intro'),
  flankerIntro('flanker_intro'),
  objectIntro('object_intro'),
  objectFinal('object_final'),
  objectStudy('object_study'),
  objectRecall('object_recall'),
  spanIntro('span_intro'),
  spanYourTurn('span_your_turn'),
  objectLong('object_long'),
  flankerLong('flanker_long'),
  choiceLong('choice_long'),
  spanLong('span_long');

  const Cue(this.id);

  final String id;

  /// `AssetSource` yolu (`assets/` öneki olmadan).
  String get assetPath => 'audio/$id.wav';
}

/// Oturum 0 alıştırmalarındaki geri bildirim tonları (konuşma değildir).
/// `server/tools/generate_tones.py` üretir.
enum Tone {
  correct('tone_correct'),
  wrong('tone_wrong');

  const Tone(this.id);

  final String id;

  String get assetPath => 'audio/$id.wav';
}
