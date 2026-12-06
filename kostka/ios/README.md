# Kostka – aplikacja na iPhone'a

Natywny projekt Xcode (`Kostka.xcodeproj`), który pokazuje stronę `../index.html` w WKWebView. Przy każdym budowaniu skrypt „Copy web app (www)” kopiuje do aplikacji `index.html`, `vendor/three.min.js`, `icons/` i manifest, więc zmiany w stronie trafiają do aplikacji automatycznie. Aplikacja działa w pełni offline; pliki są serwowane pod adresem `app://kostka/`, dzięki czemu czasy z timera i ustawienia (localStorage) zostają zapisane.

- iOS 16+, tylko iPhone, orientacja pionowa, ciemny wygląd.
- Ikona: `Kostka/Assets.xcassets/AppIcon.appiconset/AppIcon.png` (1024 × 1024, bez przezroczystości; źródło `../icons/icon-ios-fullbleed.svg`).
- Bundle ID: `pl.kostka.rubika`, wersja 1.0 (1). Zespół (Team) do podpisu trzeba wybrać w Xcode.

## Uruchomienie na swoim iPhonie

1. Otwórz `Kostka.xcodeproj` w Xcode.
2. Kliknij projekt Kostka → target Kostka → zakładka **Signing & Capabilities** → w polu **Team** wybierz swoje konto. Jeśli chcesz, zmień **Bundle Identifier** na własny.
3. Podłącz iPhone'a, wybierz go u góry okna i naciśnij ▶.

## Wysłanie do App Store

1. W Xcode wybierz u góry **Any iOS Device (arm64)**, potem menu **Product → Archive**.
2. W oknie Organizer kliknij **Distribute App → App Store Connect → Upload**.
3. W [App Store Connect](https://appstoreconnect.apple.com) utwórz aplikację (Moje aplikacje → + → Nowa aplikacja) z tym samym Bundle ID, wklej teksty z `../appstore/App-Store.md`, dodaj zrzuty z `../appstore/screenshots/iphone-6.9`, wybierz wgrany build i kliknij **Dodaj do recenzji / Wyślij do recenzji**.

Budowanie z wiersza poleceń (symulator):

```bash
xcodebuild -project Kostka.xcodeproj -scheme Kostka -destination 'platform=iOS Simulator,name=iPhone 16 Pro Max' build
```
