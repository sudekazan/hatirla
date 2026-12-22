import 'package:material_ui/material_ui.dart';

import '../stimuli/stimuli.dart';

/// Yanıt düğmelerinin en küçük yüksekliği (tasarım Bölüm 8.0: en az 96 dp).
const double minResponseButtonHeight = 112;

/// Düğmelerin altındaki boşluk: parmak, telefonun alt kenardaki "ana ekrana
/// dön" kaydırma bölgesinden uzak durur.
const double padBottomGap = 40;

/// İki görevde de aynı olan iki yanıt düğmesi: altta, solda ve sağda, ok simgeli.
///
/// Dokunuş `onPointerDown` anında bildirilir (tepki süresi için, `onTap` değil).
class ResponsePad extends StatelessWidget {
  const ResponsePad({super.key, required this.onDown, this.highlighted});

  final void Function(Side side, PointerDownEvent e) onDown;

  /// Az önce dokunulan düğme (kısa süre vurgulanır).
  final Side? highlighted;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, padBottomGap),
    child: Row(
      children: [
        Expanded(child: _button(context, Side.left)),
        const SizedBox(width: 16),
        Expanded(child: _button(context, Side.right)),
      ],
    ),
  );

  Widget _button(BuildContext context, Side side) {
    final scheme = Theme.of(context).colorScheme;
    final pressed = highlighted == side;
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (e) => onDown(side, e),
      child: Container(
        key: Key(pressed ? 'pad-${side.name}-pressed' : 'pad-${side.name}'),
        height: minResponseButtonHeight,
        decoration: BoxDecoration(
          color: pressed ? scheme.primary : scheme.surfaceContainerHighest,
          border: Border.all(color: scheme.onSurface, width: 3),
          borderRadius: BorderRadius.circular(24),
        ),
        child: Icon(
          side == Side.left ? Icons.arrow_back : Icons.arrow_forward,
          size: 64,
          color: pressed ? scheme.onPrimary : scheme.onSurface,
          semanticLabel: side == Side.left ? 'Sol' : 'Sağ',
        ),
      ),
    );
  }
}
