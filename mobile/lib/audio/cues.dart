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
  flankerIntro('flanker_intro');

  const Cue(this.id);

  final String id;

  /// `AssetSource` yolu (`assets/` öneki olmadan).
  String get assetPath => 'audio/$id.wav';
}
