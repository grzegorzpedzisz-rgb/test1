# iPhone AI Agent

Aplikacja w Swift + agent na Macu, dzięki którym AI (OpenAI / ChatGPT) może sterować Twoim iPhonem:
widzi ekran, stuka, przewija, wpisuje tekst i otwiera aplikacje. Wydajesz polecenie głosem lub tekstem
w aplikacji na iPhonie albo bezpośrednio w ChatGPT.

## Najpierw uczciwie: co jest możliwe na iOS

iOS nie pozwala zwykłej aplikacji klikać w innych aplikacjach (sandbox). Nie zmienia tego ani Swift,
ani TestFlight. Jedyny legalny sposób bez jailbreaka to **XCUITest / WebDriverAgent**, czyli mechanizm
testów UI od Apple, uruchamiany **z Maca z Xcode**. Dlatego projekt ma dwie części:

| Część | Gdzie działa | Co robi |
|---|---|---|
| `ios/` — aplikacja SwiftUI „AI Agent” | iPhone | polecenia głosowe i tekstowe, podgląd postępu, **STOP**, potwierdzenia płatności, szybkie akcje bez Maca (nawigacja, telefon, SMS) |
| `mac-agent/` — serwer Python | Mac | robi zrzuty ekranu iPhone'a i wykonuje stuknięcia przez Appium + WebDriverAgent, prowadzi pętlę z modelem OpenAI, opcjonalnie udostępnia iPhone'a ChatGPT przez MCP |

```
 iPhone: aplikacja AI Agent ──(Wi-Fi, token)──▶ Mac: server.py ──▶ OpenAI API (narzędzie computer)
                                                     │
 ChatGPT (własny konektor MCP) ──(tunel HTTPS)──────▶│
                                                     ▼
                                     Appium + WebDriverAgent ──(USB/Wi-Fi)──▶ iPhone: dowolna aplikacja
```

Ograniczenia, o których warto wiedzieć:
- **Mac musi być włączony**, a iPhone sparowany z Xcode (kablem, potem może być Wi-Fi).
- Z **darmowym kontem Apple** podpis WebDriverAgent i aplikacji wygasa po 7 dniach — trzeba je wtedy
  ponownie zbudować. Płatne konto Apple Developer (99 USD/rok) daje rok.
- Zrzuty ekranu nie wymagają ScreenCaptureKit/ReplayKit — dostarcza je WebDriverAgent.
- Użycie OpenAI API jest płatne osobno od subskrypcji ChatGPT (każdy krok = zrzut ekranu wysłany do modelu).
- Nie da się tego opublikować w App Store jako „pilota do iPhone'a” — to narzędzie do własnego użytku.

## Zabezpieczenia (wbudowane)

- Duży czerwony **STOP** w aplikacji — przerywa agenta i ChatGPT natychmiast (do naciśnięcia „Wznów”).
- Limit kroków (`MAX_STEPS`) i akcji (`MAX_ACTIONS`) na zadanie.
- **Ekrany z polem hasła nie są wysyłane do AI** — agent prosi Cię, żebyś wpisał hasło sam.
- Stuknięcie w przycisk typu „Zapłać”, „Kup”, „Apple Pay”, „Przelew”, „Usuń konto” wymaga Twojej zgody
  w aplikacji. ChatGPT takich przycisków w ogóle nie może nacisnąć.
- Lista zablokowanych aplikacji (`BLOCKED_APPS`, np. bankowe) — agent nie widzi ich ekranu i nie klika.
- Klucz OpenAI jest tylko w pliku `.env` na Macu (w `.gitignore`), nigdy w aplikacji ani w repozytorium.
- Dostęp do serwera chroni losowy token.

## Instalacja krok po kroku

### 1. Przygotuj Maca i iPhone'a
1. Zainstaluj **Xcode** z App Store i uruchom go raz. Zaloguj się: Xcode → Settings → Accounts → „+” → Apple ID.
2. Podłącz iPhone'a kablem, zaufaj komputerowi.
3. Na iPhonie włącz **Tryb dewelopera**: Ustawienia → Prywatność i ochrona → Tryb dewelopera → włącz, uruchom ponownie.
4. Na iPhonie: Ustawienia → Developer → **Enable UI Automation** → włącz.
5. Zanotuj UDID iPhone'a: Xcode → Window → Devices and Simulators → pole *Identifier*.

### 2. Aplikacja na iPhone
1. Otwórz `ios/iPhoneAgent.xcodeproj` w Xcode (16 lub nowszym).
2. Kliknij projekt → target **iPhoneAgent** → *Signing & Capabilities*: wybierz swój **Team**
   i zmień *Bundle Identifier* na unikalny, np. `com.twojenazwisko.iPhoneAgent`.
3. Wybierz swojego iPhone'a jako cel i naciśnij ▶ (Cmd+R).
4. Przy pierwszym uruchomieniu: Ustawienia → Ogólne → VPN i zarządzanie urządzeniem → zaufaj swojemu certyfikatowi.
5. Zezwól aplikacji na dostęp do sieci lokalnej, mikrofonu i rozpoznawania mowy.

*Jeśli projekt się nie otwiera:* `brew install xcodegen && cd ios && xcodegen generate`.

### 3. Appium + WebDriverAgent na Macu
```bash
brew install node python
npm install -g appium
appium driver install xcuitest
appium driver run xcuitest open-wda     # otwiera projekt WebDriverAgent w Xcode
```
W otwartym projekcie WebDriverAgent ustaw swój Team w targetach **WebDriverAgentRunner** i **WebDriverAgentLib**
oraz zmień bundle id runnera na unikalny (ten sam wpiszesz w `WDA_BUNDLE_ID`). Następnie uruchom serwer Appium
w osobnym oknie Terminala:
```bash
appium
```

### 4. Agent na Macu
```bash
cd mac-agent
python3 -m venv .venv && source .venv/bin/activate
pip install -r requirements.txt
cp .env.example .env
open -e .env        # wpisz OPENAI_API_KEY, IPHONE_UDID, APPLE_TEAM_ID, WDA_BUNDLE_ID
python server.py
```
Serwer wypisze **adres** (np. `http://192.168.1.23:8765`) i **token**. Wpisz je w aplikacji na iPhonie
(ikonka zębatki). Pierwsze polecenie trwa dłużej — Appium instaluje wtedy WebDriverAgent na iPhonie.

### 5. Użycie
W aplikacji naciśnij **Mów** i powiedz np. *„Otwórz Mapy i wyznacz trasę do najbliższej apteki”*
albo wpisz polecenie i naciśnij **Wykonaj**. Postęp widzisz w aplikacji, a przyciskiem **STOP** przerywasz w każdej chwili.

## Sterowanie bezpośrednio z ChatGPT (opcjonalnie)

ChatGPT może używać Twojego iPhone'a jako narzędzia przez własny konektor MCP (tryb deweloperski).
Wtedy to ChatGPT ogląda ekran i decyduje, co nacisnąć — nie jest potrzebny klucz OpenAI API.

1. W `.env` ustaw `ENABLE_CHATGPT_MCP=true`.
2. Wystaw serwer MCP przez tunel HTTPS, np. Cloudflare:
   ```bash
   brew install cloudflared
   cloudflared tunnel --url http://127.0.0.1:8766
   ```
   Skopiuj nazwę hosta (np. `abc-123.trycloudflare.com`) do `MCP_PUBLIC_HOST` w `.env` i uruchom ponownie `python server.py`.
3. W ChatGPT (przeglądarka): Ustawienia → Aplikacje i konektory → Zaawansowane → **Tryb deweloperski** → włącz.
   Potem „Utwórz” konektor, wklej URL wypisany przez serwer (`https://<host>/<token>/mcp`), uwierzytelnianie: brak.
4. W nowej rozmowie włącz konektor i napisz np. *„Użyj iphone-control: otwórz Ustawienia i sprawdź wersję iOS”*.

Token w adresie działa jak hasło — nie udostępniaj go. Menu i nazwy w ChatGPT mogą się zmieniać; aktualny opis:
[Developer mode w dokumentacji OpenAI](https://developers.openai.com/api/docs/guides/developer-mode).

## Struktura

```
ios/
  iPhoneAgent.xcodeproj     projekt Xcode
  iPhoneAgent/              kod SwiftUI (widoki, klient API, rozpoznawanie mowy)
  Config/Info.plist         ustawienia sieci lokalnej i URL schemes
  project.yml               zapasowy projekt dla XcodeGen
mac-agent/
  server.py                 API dla aplikacji (+ serwer MCP dla ChatGPT)
  agent_loop.py             pętla z OpenAI (narzędzie computer + open_app/open_url/go_home)
  device.py                 sterowanie iPhone'em przez Appium/WebDriverAgent
  safety.py                 zabezpieczenia
  chatgpt_mcp.py            narzędzia MCP dla ChatGPT
```

## Rozwiązywanie problemów

- **„Brak połączenia” w aplikacji** — Mac i iPhone w tej samej sieci Wi-Fi? Zapora macOS może pytać o zgodę dla Pythona — zezwól.
  Sprawdź adres w Safari na iPhonie: `http://<ip-maca>:8765/health`.
- **Błąd podpisu WebDriverAgent** — ustaw Team i unikalny bundle id w projekcie WDA (krok 3).
- **Agent klika obok** — zgłoś zrzut z logu; współrzędne są w punktach ekranu, a zrzut jest skalowany do tej samej rozdzielczości.
- **Model nie obsługuje narzędzia computer** — zmień `OPENAI_MODEL` na model z narzędziem *computer* w katalogu modeli OpenAI.
