/// Nesne–konum görevinin görselleri (Noto Emoji, Apache-2.0).
/// Lisans ve kaynaklar: `assets/objects/LICENSE`, `assets/objects/SOURCES.md`.
library;

/// Uyaran dosyalarında geçen bütün nesne adları: 8 asıl ve 4 alıştırma nesnesi.
const List<String> knownObjects = [
  'teapot',
  'cup',
  'nazar',
  'key',
  'glasses',
  'umbrella',
  'prayer_beads',
  'bread',
  'apple',
  'pencil',
  'clock',
  'ball',
];

String objectImage(String name) => 'assets/objects/$name.png';
