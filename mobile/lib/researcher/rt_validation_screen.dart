import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:material_ui/material_ui.dart';

import '../audio/cue_player.dart';
import '../audio/cues.dart';
import '../core/time.dart';
import '../data/settings_store.dart';
import '../rt/rt_clock.dart';
import '../stimuli/stimuli.dart';
import '../tasks/choice_rt_task.dart';
import '../tasks/two_choice_task.dart';

/// Zamanlama denemesinin 32 denemesi (tasarım Bölüm 16.4: cihaz başına en az 30).
///
/// Sabittir ve uyaran dosyalarına girmez; sonuçlar sunucuya gönderilmez.
List<ChoiceRtTrial> validationTrials() {
  const half = 'LLRLRRLRLLRRRLLR'; // 8 sol, 8 sağ, aynı taraf en fazla 3
  final mirror = half.split('').map((c) => c == 'L' ? 'R' : 'L').join();
  final sides = '$half$mirror';
  const n = 32;
  final waits = [
    for (var i = 0; i < n; i++) ((800 + i * 1000 / (n - 1)) / 10).round() * 10,
  ];
  return [
    for (var i = 0; i < n; i++)
      ChoiceRtTrial(
        side: sides[i] == 'L' ? Side.left : Side.right,
        waitMs: waits[(i * 13) % n],
      ),
  ];
}

class RtValidationRow {
  const RtValidationRow({
    required this.trial,
    required this.side,
    required this.rtMs,
  });

  /// 1'den başlar (ekrandaki deneme numarası).
  final int trial;
  final Side side;

  /// Zaman aşımında `null`.
  final double? rtMs;
}

class RtValidationResult {
  const RtValidationResult(this.at, this.rows);

  final DateTime at;
  final List<RtValidationRow> rows;
}

String encodeRtValidation(RtValidationResult r) => jsonEncode({
  'at': isoUtc(r.at),
  'rows': [
    for (final x in r.rows)
      {'trial': x.trial, 'side': x.side.json, 'rt_ms': x.rtMs},
  ],
});

RtValidationResult parseRtValidation(String s) {
  final j = (jsonDecode(s) as Map).cast<String, Object?>();
  return RtValidationResult(DateTime.parse(j['at']! as String), [
    for (final x in (j['rows']! as List<Object?>).cast<Map<String, Object?>>())
      RtValidationRow(
        trial: x['trial']! as int,
        side: Side.fromJson(x['side']! as String),
        rtMs: (x['rt_ms'] as num?)?.toDouble(),
      ),
  ]);
}

/// Yavaş çekim doğrulaması için seçimli tepki denemesi (araştırmacı menüsünden).
class RtValidationScreen extends StatefulWidget {
  const RtValidationScreen({
    super.key,
    required this.rt,
    required this.cues,
    required this.settings,
  });

  final RtClock rt;
  final CuePlayer cues;
  final SettingsStore settings;

  @override
  State<RtValidationScreen> createState() => _RtValidationScreenState();
}

class _RtValidationScreenState extends State<RtValidationScreen> {
  final _sink = MemoryTrialSink();
  final _trials = validationTrials();
  RtValidationResult? _result;

  Future<void> _done() async {
    final run = _sink.runs.last;
    final result = RtValidationResult(clock.now(), [
      for (final t in run.trials)
        RtValidationRow(
          trial: t.index + 1,
          side: _trials[t.index].side,
          rtMs: t.rtMs,
        ),
    ]);
    await widget.settings.setRtValidationResult(encodeRtValidation(result));
    if (mounted) setState(() => _result = result);
  }

  @override
  Widget build(BuildContext context) {
    final result = _result;
    return Scaffold(
      appBar: AppBar(title: const Text('Zamanlama denemesi')),
      body: SafeArea(
        child: result != null
            ? RtValidationTable(result: result)
            : TwoChoiceTaskView(
                warmup: const [],
                trials: choiceRtTrials(_trials),
                warmupPhase: 'test',
                trialPhase: 'test',
                stimulus: choiceRtStimulus,
                sink: _sink,
                rt: widget.rt,
                cues: widget.cues,
                intro: Cue.choiceIntro,
                introIcon: Icons.timer,
                priorAttempts: 0,
                onDone: _done,
                showTrialNumber: true,
              ),
      ),
    );
  }
}

/// Son zamanlama denemesinin sonucu (araştırmacı menüsünden).
class RtValidationResultScreen extends StatelessWidget {
  const RtValidationResultScreen({super.key, required this.settings});

  final SettingsStore settings;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Son zamanlama sonucu')),
    body: FutureBuilder<String?>(
      future: settings.getRtValidationResult(),
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        final s = snap.data;
        if (s == null) {
          return const Center(
            child: Text(
              'Kayıtlı sonuç yok.',
              key: Key('rt-none'),
              style: TextStyle(fontSize: 18),
            ),
          );
        }
        return RtValidationTable(result: parseRtValidation(s));
      },
    ),
  );
}

/// Deneme no, taraf, tepki süresi (ms, 1 ondalık) tablosu.
class RtValidationTable extends StatelessWidget {
  const RtValidationTable({super.key, required this.result});

  final RtValidationResult result;

  @override
  Widget build(BuildContext context) {
    const head = TextStyle(fontSize: 16, fontWeight: FontWeight.bold);
    const cell = TextStyle(fontSize: 16);
    Widget pad(Widget w) =>
        Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: w);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Tarih: ${result.at.toLocal().toString().substring(0, 16)}',
            style: cell,
          ),
          const SizedBox(height: 12),
          Table(
            key: const Key('rt-table'),
            children: [
              TableRow(
                children: [
                  pad(const Text('No', style: head)),
                  pad(const Text('Taraf', style: head)),
                  pad(const Text('Süre (ms)', style: head)),
                ],
              ),
              for (final r in result.rows)
                TableRow(
                  children: [
                    pad(
                      Text(
                        '${r.trial}',
                        key: Key('rt-row-${r.trial}'),
                        style: cell,
                      ),
                    ),
                    pad(Text(r.side == Side.left ? 'sol' : 'sağ', style: cell)),
                    pad(
                      Text(
                        r.rtMs == null
                            ? 'zaman aşımı'
                            : r.rtMs!.toStringAsFixed(1),
                        style: cell,
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }
}
