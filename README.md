# EmuPaint

iOS ve Android için Flutter ile yazılmış, ahşap atölye temalı resim uygulaması.

## Özellikler (ilk sürüm)
- Şövale üstünde keten tuval, ışıkla kabaran kalın boya dokusu
- 8 tüp (6 temel renk + siyah + beyaz); tüpe dokununca palete boya sıkılır
- Ahşap palette gerçekçi renk karıştırma (mavi + sarı = yeşil)
- Araçlar: yuvarlak fırça, yassı fırça, boya bıçağı, parmak
- Fırça boyutu, bezle fırça temizleme, kalem basıncı desteği
- Geri al, yeni tuval, PNG olarak kaydet/paylaş

## Çalıştırma
```
flutter pub get
flutter run            # bağlı telefon ya da emülatör
```
iOS derlemesi için macOS ve Xcode gerekir.

## Yapı
- `lib/engine/paint_surface.dart` – ıslak boya yüzeyi, karıştırma, kabartma ışığı
- `lib/engine/brush.dart` – fırça, araçlar, vuruş
- `lib/widgets/` – tuval görünümü, tüpler, simgeler
- `lib/main.dart` – atölye ekranı
