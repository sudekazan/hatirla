import 'package:flutter/services.dart';
import 'package:flutter_zxing/flutter_zxing.dart';
import 'package:material_ui/material_ui.dart';

import 'code.dart';
import 'enroll_controller.dart';

/// Araştırmacı ekranı: QR okutarak ya da kodu yazarak telefonu kaydeder.
class EnrollScreen extends StatefulWidget {
  const EnrollScreen({
    super.key,
    required this.controller,
    required this.onEnrolled,
    this.scannerBuilder,
  });

  final EnrollController controller;
  final VoidCallback onEnrolled;

  /// Testlerde kamerasız bir yer tutucu vermek için.
  final Widget Function(ValueChanged<String> onCode)? scannerBuilder;

  @override
  State<EnrollScreen> createState() => _EnrollScreenState();
}

class _EnrollScreenState extends State<EnrollScreen> {
  final _code = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final error = await widget.controller.enroll(_code.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _error = error;
    });
    if (error == null) widget.onEnrolled();
  }

  void _onScanned(String raw) {
    if (_busy) return;
    _code.text = normalizeCode(raw);
    _submit();
  }

  @override
  Widget build(BuildContext context) {
    final scanner =
        widget.scannerBuilder?.call(_onScanned) ??
        _QrScanner(onCode: _onScanned);
    return Scaffold(
      appBar: AppBar(title: const Text('Telefonu kaydet')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Katılımcının QR kodunu okutun ya da kodu yazın.',
                style: TextStyle(fontSize: 18),
              ),
              const SizedBox(height: 16),
              AspectRatio(
                aspectRatio: 1,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: scanner,
                ),
              ),
              const SizedBox(height: 24),
              TextField(
                key: const Key('enroll-code'),
                controller: _code,
                autocorrect: false,
                enableSuggestions: false,
                textCapitalization: TextCapitalization.characters,
                maxLength: 9,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[A-Za-z0-9 \-]')),
                ],
                style: const TextStyle(fontSize: 28, letterSpacing: 4),
                decoration: InputDecoration(
                  labelText: 'Katılımcı kodu',
                  border: const OutlineInputBorder(),
                  errorText: _error,
                  errorMaxLines: 3,
                ),
                onSubmitted: (_) => _submit(),
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 72,
                child: FilledButton(
                  key: const Key('enroll-submit'),
                  onPressed: _busy ? null : _submit,
                  child: _busy
                      ? const CircularProgressIndicator()
                      : const Text('Kaydet', style: TextStyle(fontSize: 22)),
                ),
              ),
              const SizedBox(height: 16),
              const Text(
                'Gizlilik metni: hatirla.sudenurkazan.com.tr/gizlilik',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 16),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QrScanner extends StatefulWidget {
  const _QrScanner({required this.onCode});
  final ValueChanged<String> onCode;

  @override
  State<_QrScanner> createState() => _QrScannerState();
}

class _QrScannerState extends State<_QrScanner> {
  final _controller = ScannerController(formats: {BarcodeFormat.qrCode});

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => BarcodeScanner(
    controller: _controller,
    onDetect: (capture) {
      final text = capture.barcode.text;
      if (text.isNotEmpty) widget.onCode(text);
    },
  );
}
