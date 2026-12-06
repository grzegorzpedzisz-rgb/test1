# Kostka – materiały do App Store

Wszystko, co trzeba wkleić w App Store Connect przy pierwszym wydaniu. Limity znaków podane w nawiasach są limitami Apple; teksty poniżej się w nich mieszczą.

## Podstawowe dane

| Pole | Wartość |
|---|---|
| Nazwa aplikacji (30) | **Kostka – nauka układania** |
| Podtytuł (30) | **Krok po kroku, od 2×2 do 5×5** |
| Język główny | polski |
| Kategoria główna | Edukacja |
| Kategoria dodatkowa | Gry → Łamigłówki (opcjonalnie) |
| Cena | bezpłatna |
| Kategoria wiekowa | 4+ (w kwestionariuszu same odpowiedzi „Brak”) |
| Identyfikator pakietu (Bundle ID) | `pl.kostka.rubika` (do zmiany na własny, np. `pl.twojenazwisko.kostka`, przed pierwszym wysłaniem) |
| Wersja / build | 1.0 / 1 |
| Szyfrowanie (export compliance) | nie używa – w aplikacji ustawione `ITSAppUsesNonExemptEncryption = NO` |

Uwaga o nazwie: nie używamy słowa „Rubik” w nazwie ani w podtytule. To zastrzeżony znak towarowy i Apple potrafi odrzucić aplikację, która go używa bez zgody właściciela. W opisie też go nie ma.

## Tekst promocyjny (170)

> Ułóż kostkę sam! Aplikacja pokazuje każdy ruch na trójwymiarowej kostce i tłumaczy, po co go robisz. Metoda warstwowa lub Fridrich, timer jak na zawodach i ćwiczenia.

## Opis (4000)

```
Kostka to polski nauczyciel układania kostki – od pierwszego ułożenia aż po metodę Fridricha.

NAUKA KROK PO KROKU
• Kostki 2×2, 3×3, 4×4 i 5×5.
• Losujesz pomieszanie albo wpisujesz własne, a aplikacja liczy rozwiązanie i odtwarza je ruch po ruchu na kostce 3D.
• Każdy etap ma opis, cel i wskazówki, a każdy ruch – wyjaśnienie po polsku.
• Dwie metody dla 3×3: warstwowa (LBL, 7 etapów) dla początkujących oraz Fridrich (CFOP: krzyż, F2L, 57 OLL, 21 PLL) dla tych, którzy chcą układać szybciej.
• Kostki 4×4 i 5×5 metodą redukcji, z obsługą parzystości.
• Kostkę obracasz palcem, tempo animacji ustawiasz suwakiem, a do każdego kroku możesz wrócić.

TIMER JAK NA ZAWODACH
• Przytrzymaj i puść, aby zacząć; stuknij, aby zatrzymać.
• Inspekcja 15 sekund z karami +2 i DNF, jak w zasadach WCA.
• Pomieszania, najlepszy czas, średnie ao5 i ao12 – osobno dla każdego rozmiaru kostki.

ZADANIA
• Ćwiczenia z wybranych etapów: druga warstwa, żółty krzyż, Sune, narożniki, krzyż, pary F2L, OLL i PLL.
• Wpisujesz lub wyklikujesz ruchy, a aplikacja sprawdza, czy cel został osiągnięty. Są podpowiedzi i licznik serii.

ALGORYTMY
• Przeglądarka przypadków F2L, OLL i PLL z podglądem na kostce i animacją każdego algorytmu.

BEZ INTERNETU, BEZ KONTA, BEZ REKLAM
Aplikacja działa w pełni offline. Nie zbiera żadnych danych – czasy i ustawienia zostają tylko na Twoim telefonie.
```

## Słowa kluczowe (100)

```
kostka,układanka,speedcubing,timer,LBL,CFOP,Fridrich,OLL,PLL,F2L,2x2,3x3,4x4,5x5,algorytmy,nauka
```

(96 znaków; bez spacji po przecinkach, bo spacje też się liczą.)

## Co nowego (wersja 1.0)

> Pierwsza wersja.

## Prywatność

**Etykieta prywatności w App Store Connect („App Privacy”):** wybierz **„Data Not Collected”** (Nie zbieramy danych). To prawda: aplikacja nie ma serwera, analityki, reklam ani logowania; nie łączy się z internetem. Czasy z timera i ustawienia są zapisane tylko lokalnie w aplikacji.

**Adres polityki prywatności (wymagany dla każdej aplikacji):** tekst jest w pliku [`polityka-prywatnosci.md`](polityka-prywatnosci.md). Repozytorium jest publiczne, więc jako adres można podać link do tego pliku na GitHubie (po scaleniu do `main`):
`https://github.com/grzegorzpedzisz-rgb/test1/blob/main/kostka/appstore/polityka-prywatnosci.md`

## Adres wsparcia (Support URL, wymagany)

Apple wymaga strony, na której użytkownik znajdzie kontakt. Najprościej:
`https://github.com/grzegorzpedzisz-rgb/test1/issues`
(zgłoszenia na GitHubie). Lepiej jednak dopisać do polityki prywatności lub osobnej strony adres e-mail do kontaktu – nie wpisałem go, bo to Twoja decyzja, jaki adres pokazać publicznie.

## Zrzuty ekranu

W folderze [`screenshots/iphone-6.9`](screenshots/iphone-6.9): 5 zrzutów 1320 × 2868 px (iPhone 6,9", zrobione na symulatorze iPhone 16 Pro Max), w formacie JPG bez przezroczystości:

1. `01-nauka.jpg` – nauka 3×3 metodą warstwową
2. `02-timer.jpg` – timer
3. `03-zadania.jpg` – zadania
4. `04-algorytmy.jpg` – algorytmy OLL
5. `05-kostka-4x4.jpg` – nauka 4×4

Rozmiar 6,9" wystarcza: App Store Connect sam zmniejsza go dla mniejszych iPhone'ów. Zrzutów iPada nie trzeba, bo aplikacja jest ustawiona tylko na iPhone'a (na iPadzie i tak da się ją zainstalować w trybie zgodności).

## Uwagi do recenzji (App Review Information → Notes)

> Aplikacja działa w pełni offline i nie wymaga logowania. Zawiera własny silnik rozwiązywania kostek 2×2–5×5, animację 3D (WebGL), timer i ćwiczenia. Interfejs jest po polsku.

Jest jedno ryzyko, o którym warto wiedzieć: Apple bywa surowe wobec aplikacji, które są „tylko stroną internetową w ramce” (wytyczna 4.2). Nasza aplikacja jest kompletna i działa bez internetu, więc powinna przejść, ale gdyby recenzent ją odrzucił z tego powodu, odpowiedzią jest dodanie kilku natywnych elementów (np. wibracje przy timerze, udostępnianie wyniku).
