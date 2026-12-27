import 'package:clock/clock.dart';
import 'package:material_ui/material_ui.dart';

import '../app_controller.dart';
import '../audio/cue_player.dart';
import '../data/models.dart';
import '../net/api_client.dart';
import '../protocol/protocol.dart';
import '../rt/rt_clock.dart';
import '../setup/setup_screen.dart' show formatHm, nextFiveMinutes;
import 'pin.dart';
import 'record_counts_screen.dart';
import 'rt_validation_screen.dart';

Future<TimeOfDay?> _showTimePicker(BuildContext context, TimeOfDay initial) =>
    showTimePicker(
      context: context,
      initialTime: initial,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );

/// Gizli köşeden: PIN sorar, doğruysa menüyü açar.
Future<void> openResearcherMenu(
  BuildContext context,
  AppController app, {
  String? deviceModel,
  RtClock? rt,
  CuePlayer? cues,
}) async {
  final hash = await app.settings.getPinHash();
  if (hash == null || !context.mounted) return;
  final ok = await showPinDialog(context, (pin) => verifyPin(pin, hash));
  if (ok != true || !context.mounted) return;
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => ResearcherMenu(
        app: app,
        deviceModel: deviceModel,
        rt: rt,
        cues: cues,
      ),
    ),
  );
}

class _Info {
  const _Info({
    required this.status,
    required this.dailyTime,
    required this.summary,
    required this.revoked,
    required this.updateRequired,
  });

  final ParticipantStatus status;
  final String? dailyTime;
  final SyncSummary summary;
  final bool revoked;
  final bool updateRequired;
}

/// Araştırmacı menüsü (yazılı; katılımcı görmez).
class ResearcherMenu extends StatefulWidget {
  const ResearcherMenu({
    super.key,
    required this.app,
    this.deviceModel,
    this.rt,
    this.cues,
    this.pickTime = _showTimePicker,
  });

  final AppController app;
  final String? deviceModel;

  /// Verilirse zamanlama denemesi menüde görünür.
  final RtClock? rt;
  final CuePlayer? cues;
  final Future<TimeOfDay?> Function(BuildContext context, TimeOfDay initial)
  pickTime;

  @override
  State<ResearcherMenu> createState() => _ResearcherMenuState();
}

class _ResearcherMenuState extends State<ResearcherMenu> {
  _Info? _info;
  String? _message;
  bool _busy = false;

  AppController get app => widget.app;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final s = app.settings;
    final info = _Info(
      status: await s.getStatus(),
      dailyTime: await s.getPendingDailyTime() ?? await s.getDailyTime(),
      summary: await app.sessions.syncSummary(),
      revoked: await s.getDeviceRevoked(),
      updateRequired: await s.getUpdateRequired(),
    );
    if (mounted) setState(() => _info = info);
  }

  Future<void> _run(Future<String?> Function() action) async {
    if (_busy) return;
    setState(() => _busy = true);
    String? message;
    try {
      message = await action();
    } on ApiException catch (e) {
      message = 'Sunucu hatası: ${e.code}';
    }
    await _reload();
    if (mounted) {
      setState(() {
        _busy = false;
        _message = message;
      });
    }
  }

  Future<String?> _changeTime() async {
    final current = _info?.dailyTime;
    final initial = current == null
        ? nextFiveMinutes(clock.now())
        : TimeOfDay(
            hour: int.parse(current.substring(0, 2)),
            minute: int.parse(current.substring(3)),
          );
    final picked = await widget.pickTime(context, initial);
    if (picked == null) return null;
    final v = formatHm(picked);
    await app.settings.setDailyTime(v);
    await app.settings.setPendingDailyTime(v);
    await app.reminders.reschedule();
    return 'Günlük saat $v olarak değiştirildi.';
  }

  Future<String?> _sendNow() async {
    await app.sessions.makePendingDue(clock.now());
    final r = await app.uploader.runOnce();
    return 'Gönderim: ${r.name}';
  }

  Future<String?> _retryFailed() async {
    final n = await app.sessions.requeueFailed(clock.now());
    final r = await app.uploader.runOnce();
    return '$n oturum yeniden denendi (${r.name}).';
  }

  /// Menüyü kapatır; kök ekran durum `NeedsSetup` olduğu için kurulumu gösterir.
  Future<String?> _startSetup() async {
    await app.refresh();
    if (mounted) await Navigator.of(context).maybePop();
    return null;
  }

  Future<String?> _refreshFromServer() async {
    await app.settings.applyServerState(await app.api.me(), now: clock.now());
    await app.refresh();
    return 'Sunucudan güncellendi.';
  }

  Future<String?> _requestNotifications() async {
    final granted = await app.reminders.requestPermission();
    await app.reminders.reschedule();
    return granted ? 'Bildirim izni verildi.' : 'Bildirim izni verilmedi.';
  }

  Future<String?> _open(Widget Function(BuildContext) page) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: page));
    return null;
  }

  /// Telefon değişimi ya da yeniden kullanım için bu telefondaki kaydı siler.
  Future<String?> _resetEnrollment() async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Bu telefondaki kayıt silinsin mi?'),
        content: const Text(
          'Kod ve bu telefondaki oturumlar silinir. Sunucudaki veriler kalır. '
          'Gönderilmemiş oturum varsa silme yapılmaz.',
        ),
        actions: [
          TextButton(
            key: const Key('reset-cancel'),
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            key: const Key('reset-confirm'),
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Kaydı sil'),
          ),
        ],
      ),
    );
    if (sure != true) return null;
    if (!await app.resetEnrollment()) {
      return 'Bu telefonda gönderilmemiş oturum var. Önce gönderin.';
    }
    if (mounted) await Navigator.of(context).maybePop();
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final info = _info;
    final scheme = Theme.of(context).colorScheme;
    Widget row(String label, String value) => Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: Text(label, style: const TextStyle(fontSize: 16))),
          const SizedBox(width: 12),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(fontSize: 18),
            ),
          ),
        ],
      ),
    );
    Widget action(
      Key key,
      IconData icon,
      String label,
      Future<String?> Function() f,
    ) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: SizedBox(
        height: 72,
        child: OutlinedButton.icon(
          key: key,
          onPressed: _busy ? null : () => _run(f),
          icon: Icon(icon),
          label: Text(label, style: const TextStyle(fontSize: 18)),
        ),
      ),
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Araştırmacı menüsü')),
      body: info == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (info.revoked)
                  Card(
                    key: const Key('warn-revoked'),
                    color: scheme.errorContainer,
                    child: const ListTile(
                      leading: Icon(Icons.block),
                      title: Text(
                        'Bu telefonun kaydı iptal edilmiş. Gönderim durdu.',
                      ),
                    ),
                  ),
                if (info.updateRequired)
                  Card(
                    key: const Key('warn-update'),
                    color: scheme.errorContainer,
                    child: const ListTile(
                      leading: Icon(Icons.system_update),
                      title: Text('Sunucu uygulamanın yeni sürümünü istiyor.'),
                    ),
                  ),
                row('Katılımcı durumu', info.status.name),
                row('Günlük saat', info.dailyTime ?? '—'),
                row('Uygulama sürümü', app.api.appVersion),
                if (widget.deviceModel != null)
                  row('Cihaz', widget.deviceModel!),
                row('Bekleyen gönderim', '${info.summary.pending}'),
                row(
                  'Son gönderim',
                  info.summary.lastSentAt == null
                      ? '—'
                      : info.summary.lastSentAt!.toLocal().toString().substring(
                          0,
                          16,
                        ),
                ),
                if (info.summary.pending > 0 &&
                    info.summary.lastRetryError != null)
                  row('Son gönderim hatası', info.summary.lastRetryError!),
                for (final (index, code) in info.summary.failed)
                  ListTile(
                    dense: true,
                    leading: Icon(Icons.error_outline, color: scheme.error),
                    title: Text('Oturum $index gönderilemedi: $code'),
                  ),
                if (_message != null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      _message!,
                      style: const TextStyle(fontSize: 16),
                    ),
                  ),
                const Divider(),
                if (app.state is NeedsSetup)
                  action(
                    const Key('start-setup'),
                    Icons.play_circle,
                    "Oturum 0'ı başlat",
                    _startSetup,
                  ),
                action(
                  const Key('change-time'),
                  Icons.schedule,
                  'Günlük saati değiştir',
                  _changeTime,
                ),
                action(
                  const Key('send-now'),
                  Icons.cloud_upload,
                  'Şimdi gönder',
                  _sendNow,
                ),
                action(
                  const Key('record-counts'),
                  Icons.format_list_numbered,
                  'Kayıt sayıları',
                  () => _open((_) => RecordCountsScreen(store: app.sessions)),
                ),
                if (info.summary.failed.isNotEmpty)
                  action(
                    const Key('retry-failed'),
                    Icons.replay,
                    'Başarısızları yeniden dene',
                    _retryFailed,
                  ),
                action(
                  const Key('refresh-server'),
                  Icons.sync,
                  'Sunucudan güncelle',
                  _refreshFromServer,
                ),
                action(
                  const Key('notify-permission'),
                  Icons.notifications_active,
                  'Bildirim izni iste',
                  _requestNotifications,
                ),
                if (widget.rt != null && widget.cues != null) ...[
                  action(
                    const Key('rt-validation'),
                    Icons.timer,
                    'Zamanlama denemesi (yavaş çekim)',
                    () => _open(
                      (_) => RtValidationScreen(
                        rt: widget.rt!,
                        cues: widget.cues!,
                        settings: app.settings,
                      ),
                    ),
                  ),
                  action(
                    const Key('rt-last-result'),
                    Icons.table_chart,
                    'Son zamanlama sonucu',
                    () => _open(
                      (_) => RtValidationResultScreen(settings: app.settings),
                    ),
                  ),
                ],
                action(
                  const Key('reset-enrollment'),
                  Icons.delete_forever,
                  'Bu telefondaki kaydı sil',
                  _resetEnrollment,
                ),
              ],
            ),
    );
  }
}
