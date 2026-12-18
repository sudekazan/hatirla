# Ses dosyalarının lisansı

Uygulama kodu MIT lisanslıdır. Bu klasördeki `.wav` ses dosyaları **ayrı bir lisans** taşır.

## Kullanılan ses

- **Araç:** [Piper](https://github.com/OHF-Voice/piper1-gpl) metinden sese aracı (sürüm 1.9). Araç yalnızca sesleri üretmek için kullanıldı; uygulamanın parçası değildir.
- **Ses modeli:** `tr_TR-dfki-medium` ([rhasspy/piper-voices](https://huggingface.co/rhasspy/piper-voices/tree/main/tr/tr_TR/dfki/medium)).
- **Veri seti:** DFKI Türkçe konuşma verisi ([marytts/dfki-ot-data](https://github.com/marytts/dfki-ot-data/)).
- **Lisans:** [Creative Commons Atıf-GayriTicari-AynıLisanslaPaylaş 4.0 (CC BY-NC-SA 4.0)](https://creativecommons.org/licenses/by-nc-sa/4.0/).

## Bunun anlamı

- Ses dosyaları yalnızca **ticari olmayan** amaçlarla kullanılabilir. Hatırla bir bitirme projesi ve araştırma uygulamasıdır.
- Ses dosyaları paylaşılırken yukarıdaki kaynak ve lisans belirtilmelidir.
- Bu ses dosyaları ya da onlardan türetilen sesler yine CC BY-NC-SA 4.0 ile paylaşılmalıdır.
- Uygulama ticari bir ürüne dönüşürse bu sesler değiştirilmelidir (ör. insan sesiyle kayıt).

## Yeniden üretmek

Metinler `metinler.tr.txt` dosyasındadır. `server/` klasöründen:

```bash
python -m tools.generate_audio --piper-model <yol>/tr_TR-dfki-medium.onnx
```

Komut, `piper` programının `PATH` içinde olmasını bekler (`pip install piper-tts`).
