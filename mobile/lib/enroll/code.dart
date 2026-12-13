import '../net/api_client.dart';

const String codeAlphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
const int codeLength = 6;

final _validCode = RegExp('^[$codeAlphabet]{$codeLength}\$');

/// Sunucudaki `normalize_code` ile aynı kural: boşluk ve tire silinir,
/// yalnızca ASCII küçük harfler büyütülür.
String normalizeCode(String raw) {
  final out = StringBuffer();
  for (final r in raw.runes) {
    final ch = String.fromCharCode(r);
    if (ch == '-' || ch.trim().isEmpty) continue;
    out.write(r >= 0x61 && r <= 0x7A ? String.fromCharCode(r - 32) : ch);
  }
  return out.toString();
}

bool isValidCode(String normalized) => _validCode.hasMatch(normalized);

String enrollErrorMessage(ApiException e) => switch (e.code) {
  'invalid_code' => 'Kod bulunamadı. Kodu kontrol edin.',
  'device_already_enrolled' => 'Bu katılımcının başka bir telefonu kayıtlı. Önce panelden eski telefonu iptal edin.',
  'participant_withdrawn' => 'Bu katılımcı çalışmadan ayrılmış.',
  'rate_limited' =>
    'Çok fazla deneme yapıldı. Bir dakika sonra tekrar deneyin.',
  'update_required' => 'Uygulamanın yeni sürümünü yükleyin.',
  'network' => 'Sunucuya ulaşılamadı. İnternet bağlantısını kontrol edin.',
  final other => 'Beklenmeyen bir hata oluştu ($other).',
};
