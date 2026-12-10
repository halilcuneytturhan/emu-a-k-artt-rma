# EmuPaint

iOS ve Android için Flutter ile yazılmış, ahşap atölye temalı resim uygulaması.

## Özellikler
- Şövale üstünde keten tuval, ışıkla kabaran kalın boya dokusu
- 8 tüp (6 temel renk + siyah + beyaz); tüpe dokununca palete boya sıkılır
- Ahşap palette gerçekçi renk karıştırma (mavi + sarı = yeşil)
- Araçlar: yuvarlak fırça, yassı fırça, boya bıçağı, parmak
- Su kavanozu: fırçayı batırınca boya incelir, saydamlaşır ve daha kolay karışır
- Fırça boyutu (seçerken tuvalde önizleme), bezle fırça temizleme, kalem basıncı desteği
- İlk girişte 5 adımlık tanıtım (menüdeki "Nasıl kullanılır?" ile tekrar açılır)
- Renk damlalığı: tuvalde ya da palette basılı tutunca o renk fırçaya alınır
- Galeri: resimler (paletle birlikte) cihazda saklanır, otomatik kaydedilir, açılıp devam edilir, kopyalanır, silinir
- Geri al / ileri al, iki parmakla yakınlaştırma ve kaydırma (iki parmakla dokununca sıfırlanır)
- Fotoğraflar'a kaydetme ve paylaşma
- Tablette yatay düzen

## Çalıştırma
```
flutter pub get
flutter run            # bağlı telefon ya da emülatör
```
iOS derlemesi için macOS ve Xcode gerekir.

## Uygulama simgesi
Simge koddan üretilir: `flutter test tool/make_icon_test.dart` ve ardından
`dart run flutter_launcher_icons`.

## Yapı
- `lib/engine/paint_surface.dart` – ıslak boya yüzeyi, karıştırma, kabartma ışığı
- `lib/engine/brush.dart` – fırça, araçlar, vuruş
- `lib/data/artwork_store.dart` – resimleri cihazda saklama
- `lib/screens/gallery_screen.dart` – ana ekran (galeri)
- `lib/screens/studio_screen.dart` – çizim ekranı
- `lib/widgets/` – tuval görünümü, tüpler, bez, simgeler

## Mağaza ekran görüntüleri
`flutter test tool/store_screenshots_test.dart` → `store_assets/screenshots/`

## Yazı tipi
Sistem yazı tipi: iPhone/iPad'de San Francisco, Android'de Roboto.

## Tuval ve düzen
- Yeni resimde tuval biçimi: Dikey (1200×1600), Yatay (1600×1200), Kare (1400×1400).
- Odak modu: tuvalin köşesindeki düğme ya da paneli aşağı kaydırma; palet ince şeride iner.
- Telefon ve tablet her yönde çalışır; geniş ekranda tuval ve palet yan yana durur.
