# Kostka Rubika – nauka, timer i zadania

Jednoplikowa aplikacja webowa (`index.html`, HTML + CSS + JS, widok 3D w three.js r128 dołączonym lokalnie w `vendor/three.min.js`) do nauki układania kostki Rubika. Przeniesiona 1:1 z artefaktu Claude „Kostka Rubika – nauka, timer i zadania” (wersja `1796425826-121c`, sha256 `14d737a2…f47a7`), żeby dalsze prace szły w tym repozytorium.

Uruchomienie: otwórz `index.html` w przeglądarce (działa bez internetu). Interfejs jest po polsku i przystosowany do telefonu (tryb „dodaj do ekranu głównego” na iOS).

## Aplikacja iOS i App Store

- `ios/` – projekt Xcode z aplikacją na iPhone'a (instrukcja w `ios/README.md`).
- `appstore/` – teksty do App Store Connect, polityka prywatności i zrzuty ekranu iPhone 6,9".

## Układ ekranu

Na górze menu zakładek, pod nim wybór rozmiaru kostki (2×2–5×5; w Zadaniach i Algorytmach zawsze 3×3), niżej podgląd 3D z przyciskami odtwarzania, a pod spodem wybór metody i samouczek.

## Ikona

`icons/icon.svg` (źródło) oraz PNG: `favicon-32.png`, `apple-touch-icon.png` (180), `icon-192.png`, `icon-512.png`, `icon-maskable-512.png`. Podpięte w `index.html` i w `manifest.webmanifest`, więc kostka pokazuje się jako ikona na ekranie głównym telefonu.

## Co potrafi

Cztery zakładki:

- **🎓 Nauka** – kostki 2×2, 3×3, 4×4 i 5×5. Losuje pomieszanie (lub przyjmuje własne), liczy rozwiązanie i odtwarza je ruch po ruchu w 3D z opisem każdego etapu i ruchu.
  - 3×3: metoda warstwowa **LBL** (7 etapów) albo **Fridrich/CFOP** (optymalny krzyż przez BFS, F2L z tabeli przypadków, 57 OLL, 21 PLL).
  - 2×2: metoda warstwowa (3 etapy).
  - 4×4 / 5×5: metoda redukcji (środki, parowanie krawędzi, potem LBL lub CFOP; parzystości OLL/PLL dla 4×4 i parzystość krawędzi dla 5×5).
  - Gdy solver zawiedzie, włącza się tryb swobodny z klawiaturą ruchów.
- **⏱ Timer** – timer w stylu WCA (przytrzymaj/puść, inspekcja 15 s z +2/DNF), pomieszania, statystyki (najlepszy, ao5, ao12, średnia), kary, sesje zapisywane w `localStorage` osobno dla każdego rozmiaru.
- **🧩 Zadania** – ćwiczenia na 3×3: losowe przypadki z poszczególnych etapów LBL (druga warstwa, żółty krzyż, Sune, narożniki) i CFOP (krzyż, pary F2L, OLL, PLL). Wpisujesz lub wyklikujesz ruchy, aplikacja sprawdza cel; są podpowiedzi, wzorzec i licznik serii.
- **📚 Algorytmy** – przeglądarka przypadków F2L / OLL / PLL z podglądem na kostce i animacją algorytmu.

## Budowa kodu (wszystko w `index.html`)

| Fragment | Co robi |
|---|---|
| `Cube` | model kostki N×N (pozycje elementów i naklejek, ruchy w notacji WCA: `R`, `Rw`, `3Rw`, `2R`, `M/E/S`, `x/y/z`) |
| `solveLBL`, `solveFridrich`, `solve2x2`, `Big.solve` | solvery dla poszczególnych metod i rozmiarów |
| `OLL_ALGS`, `PLL_ALGS`, `F2L_TABLE` | bazy algorytmów |
| `STAGES` | polskie opisy etapów i wskazówki |
| `Viewer` | widok 3D (three.js), animacje ruchów, obracanie kamerą |
| `Learn`, `Timer`, `Task`, `Algs` | logika czterech zakładek |

## Stan

Działająca, kompletna wersja z poprzedniego czatu. Nie ma testów ani podziału na moduły; całość to jeden plik ~120 KB.

## Oczywiste następne kroki

1. Rozbić `index.html` na moduły (model, solvery, widok, UI) i dodać testy solverów (np. Node + losowe pomieszania, sprawdzenie `solved()`).
2. Dodać service worker, żeby wersja webowa działała offline także jako PWA.
3. Wprowadzanie stanu prawdziwej kostki (kolorowanie ścian lub skan kamerą) zamiast tylko pomieszania w notacji.
4. Pomieszania WCA z losowego stanu (random-state) zamiast losowych ruchów.
5. Eksport/import sesji timera i więcej statystyk (ao50/ao100, wykres).
