import 'package:material_ui/material_ui.dart';

import '../core/local_date.dart';
import '../data/models.dart';
import '../data/session_store.dart';

/// Telefondaki oturumların deneme sayıları. Paneldeki "Deneme" sütunuyla
/// karşılaştırılır; ekran görüntüsü paylaşılabilsin diye kod gösterilmez.
class RecordCountsScreen extends StatefulWidget {
  const RecordCountsScreen({super.key, required this.store});

  final SessionStore store;

  @override
  State<RecordCountsScreen> createState() => _RecordCountsScreenState();
}

class _RecordCountsScreenState extends State<RecordCountsScreen> {
  List<SessionCount>? _counts;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final counts = await widget.store.sessionCounts();
    if (mounted) setState(() => _counts = counts);
  }

  /// Paneldeki adlarla aynı.
  static String _name(SessionCount c) {
    final name = c.index == 0 ? 'Kurulum' : 'Oturum ${c.index}';
    final half = !c.completed && c.state != UploadState.open;
    return half ? '$name (yarım)' : name;
  }

  static String _date(LocalDate d) {
    String two(int v) => v.toString().padLeft(2, '0');
    return '${two(d.day)}.${two(d.month)}.${d.year}';
  }

  static String _state(SessionCount c) => switch (c.state) {
    UploadState.open => 'Sürüyor',
    UploadState.pending => 'Bekliyor',
    UploadState.sent => 'Gönderildi',
    UploadState.failed => 'Gönderilemedi: ${c.error ?? 'bilinmiyor'}',
  };

  @override
  Widget build(BuildContext context) {
    final counts = _counts;
    const big = TextStyle(fontSize: 18);
    return Scaffold(
      appBar: AppBar(title: const Text('Kayıt sayıları')),
      body: SafeArea(
        child: counts == null
            ? const Center(child: CircularProgressIndicator())
            : counts.isEmpty
            ? const Padding(
                padding: EdgeInsets.all(16),
                child: Text('Henüz kayıt yok.', style: big),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      'Toplam: ${counts.length} oturum, '
                      '${counts.fold(0, (n, c) => n + c.trials)} deneme',
                      style: big.copyWith(fontWeight: FontWeight.w600),
                    ),
                  ),
                  const Divider(height: 1),
                  Expanded(
                    child: ListView(
                      children: [
                        for (final c in counts)
                          ListTile(
                            title: Text(_name(c), style: big),
                            subtitle: Text(
                              '${_date(c.localDate)} · ${_state(c)}',
                            ),
                            trailing: Text(
                              '${c.trials}',
                              style: const TextStyle(fontSize: 22),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
