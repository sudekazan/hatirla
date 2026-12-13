import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:material_ui/material_ui.dart';

const int _maxIterations = 10000000;

/// Sunucudaki `hash_pin` biçimini doğrular: `pbkdf2_sha256$<tur>$<tuz_b64>$<özet_b64>`.
bool verifyPinSync(String pin, String encoded) {
  final parts = encoded.split(r'$');
  if (parts.length != 4 || parts[0] != 'pbkdf2_sha256') return false;
  final rounds = int.tryParse(parts[1]);
  if (rounds == null || rounds < 1 || rounds > _maxIterations) return false;
  final Uint8List salt;
  final Uint8List expected;
  try {
    salt = base64.decode(parts[2]);
    expected = base64.decode(parts[3]);
  } on FormatException {
    return false;
  }
  if (expected.length != 32) return false;
  final actual = _pbkdf2Sha256(utf8.encode(pin), salt, rounds);
  var diff = 0;
  for (var i = 0; i < 32; i++) {
    diff |= actual[i] ^ expected[i];
  }
  return diff == 0;
}

/// PBKDF2-HMAC-SHA256, tek blok (32 bayt).
Uint8List _pbkdf2Sha256(List<int> password, List<int> salt, int rounds) {
  final hmac = Hmac(sha256, password);
  var u = hmac.convert([...salt, 0, 0, 0, 1]).bytes;
  final out = Uint8List.fromList(u);
  for (var i = 1; i < rounds; i++) {
    u = hmac.convert(u).bytes;
    for (var j = 0; j < out.length; j++) {
      out[j] ^= u[j];
    }
  }
  return out;
}

/// Doğrulamayı ayrı bir isolate'te yapar (100 000 tur ekranı dondurmasın).
Future<bool> verifyPin(String pin, String encoded) =>
    Isolate.run(() => verifyPinSync(pin, encoded));

/// 4 haneli PIN ister; doğruysa `true`, vazgeçilirse `null` döner.
Future<bool?> showPinDialog(
  BuildContext context,
  Future<bool> Function(String pin) verify,
) => showDialog<bool>(
  context: context,
  builder: (_) => PinDialog(verify: verify),
);

class PinDialog extends StatefulWidget {
  const PinDialog({super.key, required this.verify});

  final Future<bool> Function(String pin) verify;

  @override
  State<PinDialog> createState() => _PinDialogState();
}

class _PinDialogState extends State<PinDialog> {
  String _pin = '';
  bool _wrong = false;
  bool _checking = false;

  Future<void> _press(String key) async {
    if (_checking) return;
    setState(() {
      _wrong = false;
      _pin = key == 'del'
          ? (_pin.isEmpty ? '' : _pin.substring(0, _pin.length - 1))
          : (_pin.length < 4 ? _pin + key : _pin);
    });
    if (_pin.length < 4) return;
    setState(() => _checking = true);
    final ok = await widget.verify(_pin);
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _checking = false;
        _wrong = true;
        _pin = '';
      });
    }
  }

  Widget _key(String k) => Padding(
    padding: const EdgeInsets.all(3),
    child: SizedBox(
      width: 72,
      height: 72,
      child: OutlinedButton(
        key: Key('pin-$k'),
        style: OutlinedButton.styleFrom(padding: EdgeInsets.zero),
        onPressed: () => _press(k),
        child: k == 'del'
            ? const Icon(Icons.backspace_outlined, semanticLabel: 'Sil')
            : Text(k, style: const TextStyle(fontSize: 28)),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Araştırmacı PIN'),
    scrollable: true,
    insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
    contentPadding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
    content: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          List.generate(4, (i) => i < _pin.length ? '●' : '○').join(' '),
          style: const TextStyle(fontSize: 32),
        ),
        SizedBox(
          height: 24,
          child: _checking
              ? const LinearProgressIndicator()
              : _wrong
              ? Text(
                  'PIN yanlış',
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                )
              : null,
        ),
        for (final row in const [
          ['1', '2', '3'],
          ['4', '5', '6'],
          ['7', '8', '9'],
          ['', '0', 'del'],
        ])
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final k in row)
                k.isEmpty ? const SizedBox(width: 78) : _key(k),
            ],
          ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Vazgeç'),
      ),
    ],
  );
}
