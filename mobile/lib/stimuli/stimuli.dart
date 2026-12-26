import 'dart:convert';

import 'package:flutter/services.dart';

/// Uyaran sürümü; dosyalar `assets/stimuli/v1/` altındadır.
const String stimulusVersion = 'v1';

/// Oturum sayısı (0–15), her biri için bir dosya.
const int stimulusSessions = 16;

/// Yanıt tarafı: sol ya da sağ düğme.
enum Side {
  left,
  right;

  static Side fromJson(String v) => switch (v) {
    'left' => Side.left,
    'right' => Side.right,
    _ => throw ArgumentError.value(v, 'side'),
  };

  String get json => name;
}

/// Seçimli tepki denemesi: daire hangi tarafta, ne kadar beklenecek.
class ChoiceRtTrial {
  const ChoiceRtTrial({required this.side, required this.waitMs});

  factory ChoiceRtTrial.fromJson(Map<String, Object?> j) => ChoiceRtTrial(
    side: Side.fromJson(j['side']! as String),
    waitMs: j['wait_ms']! as int,
  );

  final Side side;
  final int waitMs;

  Map<String, Object?> toJson() => {'side': side.json, 'wait_ms': waitMs};
}

/// Oklu dikkat denemesi: ortadaki okun yönü, yan okların uyumu, sonraki boşluk.
class FlankerTrial {
  const FlankerTrial({
    required this.target,
    required this.congruent,
    required this.itiMs,
  });

  factory FlankerTrial.fromJson(Map<String, Object?> j) => FlankerTrial(
    target: Side.fromJson(j['target']! as String),
    congruent: j['congruent']! as bool,
    itiMs: j['iti_ms']! as int,
  );

  final Side target;
  final bool congruent;
  final int itiMs;

  Map<String, Object?> toJson() => {
    'target': target.json,
    'congruent': congruent,
    'iti_ms': itiMs,
  };
}

List<T> _list<T>(Object? v, T Function(Map<String, Object?>) f) => [
  for (final x in v! as List<Object?>) f((x! as Map).cast<String, Object?>()),
];

class ChoiceRtSet {
  const ChoiceRtSet({
    required this.setId,
    required this.warmup,
    required this.trials,
  });

  factory ChoiceRtSet.fromJson(Map<String, Object?> j) => ChoiceRtSet(
    setId: j['set_id']! as String,
    warmup: _list(j['warmup'], ChoiceRtTrial.fromJson),
    trials: _list(j['trials'], ChoiceRtTrial.fromJson),
  );

  final String setId;
  final List<ChoiceRtTrial> warmup;
  final List<ChoiceRtTrial> trials;
}

class FlankerSet {
  const FlankerSet({
    required this.setId,
    required this.warmup,
    required this.trials,
  });

  factory FlankerSet.fromJson(Map<String, Object?> j) => FlankerSet(
    setId: j['set_id']! as String,
    warmup: _list(j['warmup'], FlankerTrial.fromJson),
    trials: _list(j['trials'], FlankerTrial.fromJson),
  );

  final String setId;
  final List<FlankerTrial> warmup;
  final List<FlankerTrial> trials;
}

/// Nesne–konum görevinde bir nesne ve hücresi (0–15, soldan sağa, yukarıdan aşağı).
class ObjectPair {
  const ObjectPair({required this.object, required this.cell});

  factory ObjectPair.fromJson(Map<String, Object?> j) =>
      ObjectPair(object: j['object']! as String, cell: j['cell']! as int);

  final String object;
  final int cell;
}

List<String>? _names(Object? v) =>
    v == null ? null : [for (final x in v as List<Object?>) x! as String];

/// Nesne–konum seti. Sırası `null` olan bölüm o oturumda yapılmaz.
class ObjectLocationSet {
  const ObjectLocationSet({
    required this.setId,
    required this.rows,
    required this.cols,
    required this.pairs,
    required this.studyOrder,
    required this.immediateOrder,
    required this.delayedOrder,
  });

  factory ObjectLocationSet.fromJson(Map<String, Object?> j) {
    final grid = (j['grid']! as Map).cast<String, Object?>();
    return ObjectLocationSet(
      setId: j['set_id']! as String,
      rows: grid['rows']! as int,
      cols: grid['cols']! as int,
      pairs: _list(j['pairs'], ObjectPair.fromJson),
      studyOrder: _names(j['study_order']),
      immediateOrder: _names(j['immediate_recall_order']),
      delayedOrder: _names(j['delayed_recall_order']),
    );
  }

  final String setId;
  final int rows;
  final int cols;
  final List<ObjectPair> pairs;
  final List<String>? studyOrder;
  final List<String>? immediateOrder;
  final List<String>? delayedOrder;

  int cellOf(String object) {
    for (final p in pairs) {
      if (p.object == object) return p.cell;
    }
    throw ArgumentError.value(object, 'object');
  }
}

/// Uzamsal dizi seti: 9 karenin normalleştirilmiş merkezleri ve diziler.
class SpatialSpanSet {
  const SpatialSpanSet({
    required this.setId,
    required this.layout,
    required this.sequences,
  });

  factory SpatialSpanSet.fromJson(Map<String, Object?> j) => SpatialSpanSet(
    setId: j['set_id']! as String,
    layout: [
      for (final p in j['layout']! as List<Object?>)
        if (p case [final num x, final num y])
          Offset(x.toDouble(), y.toDouble())
        else
          throw FormatException('Kare yerleşimi (x, y) değil', p),
    ],
    sequences: [
      for (final q in j['sequences']! as List<Object?>)
        [for (final i in q! as List<Object?>) i! as int],
    ],
  );

  final String setId;
  final List<Offset> layout;
  final List<List<int>> sequences;
}

/// Bir oturumun uyaranları. [raw], dosyanın tamamıdır.
class SessionStimuli {
  const SessionStimuli({
    required this.session,
    required this.choiceRt,
    required this.flanker,
    this.objectLocation,
    this.spatialSpan,
    required this.raw,
  });

  factory SessionStimuli.fromJson(Map<String, Object?> j) {
    final tasks = (j['tasks']! as Map).cast<String, Object?>();
    Map<String, Object?>? task(String name) =>
        (tasks[name] as Map?)?.cast<String, Object?>();
    final c = task('choice_rt');
    final f = task('flanker');
    final o = task('object_location');
    final sp = task('spatial_span');
    return SessionStimuli(
      session: j['session']! as int,
      choiceRt: c == null ? null : ChoiceRtSet.fromJson(c),
      flanker: f == null ? null : FlankerSet.fromJson(f),
      objectLocation: o == null ? null : ObjectLocationSet.fromJson(o),
      spatialSpan: sp == null ? null : SpatialSpanSet.fromJson(sp),
      raw: j,
    );
  }

  final int session;
  final ChoiceRtSet? choiceRt;
  final FlankerSet? flanker;
  final ObjectLocationSet? objectLocation;
  final SpatialSpanSet? spatialSpan;
  final Map<String, Object?> raw;
}

/// Uygulamayla gelen bütün oturumların uyaranları.
class StimulusLibrary {
  StimulusLibrary._(this._sessions);

  factory StimulusLibrary.fromMaps(Map<int, Map<String, Object?>> docs) =>
      StimulusLibrary._({
        for (final e in docs.entries) e.key: SessionStimuli.fromJson(e.value),
      });

  static String assetPath(int session) =>
      'assets/stimuli/$stimulusVersion/'
      'session_${session.toString().padLeft(2, '0')}.json';

  /// Bütün dosyaları yükler; biri eksik ya da bozuksa hata verir.
  static Future<StimulusLibrary> load(AssetBundle bundle) async {
    final docs = <int, Map<String, Object?>>{};
    for (var i = 0; i < stimulusSessions; i++) {
      final text = await bundle.loadString(assetPath(i), cache: false);
      final doc = (jsonDecode(text) as Map).cast<String, Object?>();
      if (doc['version'] != stimulusVersion || doc['session'] != i) {
        throw FormatException('Uyaran dosyası beklenen oturum değil', i);
      }
      docs[i] = doc;
    }
    return StimulusLibrary.fromMaps(docs);
  }

  final Map<int, SessionStimuli> _sessions;

  SessionStimuli session(int index) =>
      _sessions[index] ?? (throw ArgumentError.value(index, 'index'));
}
