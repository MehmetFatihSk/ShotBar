<p align="center">
  <img src="Resources/AppIcon.png" width="128" height="128" alt="ShotBar uygulama ikonu">
</p>

<h1 align="center">ShotBar</h1>

<p align="center">macOS için menü çubuğunda çalışan ekran görüntüsü rafı. Swift ve AppKit ile yazıldı.</p>

## Ne işe yarar

İmleci ekranın sağ kenarına götürdüğünde son aldığın ekran görüntüleri küçük bir panelde
listelenir; buradan istediğin uygulamaya sürükleyip bırakabilirsin.

macOS, ekran görüntüsü aldıktan sonra küçük önizlemeyi sağ alt köşede yalnızca birkaç
saniye gösterir. ShotBar, o önizleme kaybolduktan sonra da aynı dosyalara aynı köşeden
erişmeyi sağlar.

## Özellikler

- İmleç ekranın sağ kenarına geldiğinde açılan panel
- Son ekran görüntülerinin küçük resimleriyle, yeniden eskiye sıralı listesi
- Sürükle bırak ile dosyayı başka uygulamalara aktarma
- Çift tıklayarak açma; sağ tık menüsünden Finder'da gösterme, kopyalama ve çöp sepetine taşıma
- Uygulama genelinde açık ve koyu mod seçimi
- Menü çubuğundan köşe tetikleyicisini kapatma ve oturum açılışında başlatma

## Gereksinimler

- macOS 13 veya üzeri
- Xcode komut satırı araçları (`xcode-select --install`)

## Derleme

```sh
./build.sh
```

Betik `build/ShotBar.app` paketini üretir ve ad hoc imzalar. Uygulamayı kurmak için:

```sh
ditto build/ShotBar.app /Applications/ShotBar.app
open /Applications/ShotBar.app
```

İlk açılışta macOS, ekran görüntülerinin bulunduğu klasöre erişim izni ister. İzin
verilmezse panel boş görünür.

## Kullanım

Uygulama yalnızca menü çubuğunda çalışır, Dock'ta görünmez. Menü çubuğundaki simgeye
tıklandığında açılan panelden:

- **Paneli Göster**: görüntü listesini imleci köşeye götürmeden açar
- **Klasörü Aç**: ekran görüntüsü klasörünü Finder'da açar
- **Köşe Tetikleyici Açık**: sağ kenardaki tetikleyiciyi açıp kapatır
- **Oturum Açılışında Başlat**: uygulamayı giriş öğelerine ekler
- Sağ üstteki simge açık ve koyu mod arasında geçiş yapar

## Ekran görüntüsü klasörü

ShotBar, macOS'un ekran görüntüsü klasörü ayarını (`com.apple.screencapture location`)
okur, ayar tanımlı değilse masaüstünü kullanır. Klasörü değiştirmek için:

```sh
defaults write com.apple.screencapture location ~/Pictures/Screenshots
killall SystemUIServer
```

## Yapılandırma

Panel boyutu, tetikleme bölgesi, gecikme süreleri ve listelenen dosya türleri
`Sources/main.swift` dosyasının başındaki `Config` içinde tanımlıdır. Değerleri
değiştirdikten sonra `./build.sh` ile yeniden derleyin.

## Uygulama ikonu

`Resources/GenerateIcon.swift` 1024x1024 ana görseli çizer ve standart macOS iconset
boyutlarına indirger. `Resources/make_icns.py` bu PNG'lerden `AppIcon.icns` üretir.

```sh
swiftc Resources/GenerateIcon.swift -o /tmp/GenerateIcon
/tmp/GenerateIcon /tmp/AppIcon.iconset
python3 Resources/make_icns.py /tmp/AppIcon.iconset Resources/AppIcon.icns
```
