import 'dart:async';

import 'package:material_ui/material_ui.dart';

/// Köşedeki görünmez alan: [hold] süre basılı tutulunca [onUnlock].
class HiddenCorner extends StatefulWidget {
  const HiddenCorner({
    super.key,
    required this.onUnlock,
    this.hold = const Duration(seconds: 5),
  });

  final VoidCallback onUnlock;
  final Duration hold;

  @override
  State<HiddenCorner> createState() => _HiddenCornerState();
}

class _HiddenCornerState extends State<HiddenCorner> {
  Timer? _timer;

  void _cancel() {
    _timer?.cancel();
    _timer = null;
  }

  @override
  void dispose() {
    _cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.opaque,
    onPointerDown: (_) {
      _cancel();
      _timer = Timer(widget.hold, () {
        _timer = null;
        widget.onUnlock();
      });
    },
    onPointerUp: (_) => _cancel(),
    onPointerCancel: (_) => _cancel(),
    child: const SizedBox(width: 72, height: 72),
  );
}

/// Beş yüzlü ölçek; soldan sağa 1→5 (karar 16).
class FaceScale extends StatelessWidget {
  const FaceScale({
    super.key,
    required this.onSelected,
    required this.happyIsHigh,
  });

  final ValueChanged<int> onSelected;

  /// `true`: 5 mutlu yüz (uyku). `false`: 1 mutlu yüz (yorgunluk).
  final bool happyIsHigh;

  static const _sadToHappy = [
    Icons.sentiment_very_dissatisfied,
    Icons.sentiment_dissatisfied,
    Icons.sentiment_neutral,
    Icons.sentiment_satisfied,
    Icons.sentiment_very_satisfied,
  ];

  static const _sleepNames = ['Çok kötü', 'Kötü', 'Orta', 'İyi', 'Çok iyi'];
  static const _fatigueNames = [
    'Hiç yorgun değil',
    'Az yorgun',
    'Orta',
    'Yorgun',
    'Çok yorgun',
  ];

  /// Yüzler ekranın bütün genişliğini paylaşır: 360 dp'lik telefonda her biri
  /// 72 dp olur. Aradaki boşluk yalnızca görünüştedir, dokunma alanına dahildir.
  @override
  Widget build(BuildContext context) {
    final icons = happyIsHigh ? _sadToHappy : _sadToHappy.reversed.toList();
    final names = happyIsHigh ? _sleepNames : _fatigueNames;
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        for (var i = 0; i < 5; i++)
          Expanded(
            child: Semantics(
              button: true,
              child: InkWell(
                key: Key('face-${i + 1}'),
                onTap: () => onSelected(i + 1),
                child: Container(
                  height: 112,
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  decoration: BoxDecoration(
                    border: Border.all(color: scheme.outline),
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Icon(
                    icons[i],
                    size: 56,
                    color: scheme.primary,
                    semanticLabel: names[i],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Bitiş sorusu: tek başına mı (tek kişi), yardımla mı (iki kişi).
class BigIconChoice extends StatelessWidget {
  const BigIconChoice({super.key, required this.onSelected});

  /// `true`: tek başına.
  final ValueChanged<bool> onSelected;

  Widget _button(Key key, IconData icon, String label, bool value) => Expanded(
    child: Padding(
      padding: const EdgeInsets.all(8),
      child: SizedBox(
        height: 160,
        child: OutlinedButton(
          key: key,
          onPressed: () => onSelected(value),
          child: Icon(icon, size: 96, semanticLabel: label),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Row(
    children: [
      _button(const Key('alone'), Icons.person, 'Tek başıma', true),
      _button(const Key('together'), Icons.people, 'Yardımla', false),
    ],
  );
}

/// Ana ekrandaki ilerleme: dolu ve boş daireler (renk tek başına anlam taşımaz).
class DotsRow extends StatelessWidget {
  const DotsRow({super.key, required this.done, this.total = 14});

  final int done;
  final int total;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurface;
    return Semantics(
      label: '$done / $total',
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        runSpacing: 8,
        children: [
          for (var i = 0; i < total; i++)
            Container(
              width: 18,
              height: 18,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: i < done ? color : null,
                border: Border.all(color: color, width: 2),
              ),
            ),
        ],
      ),
    );
  }
}
