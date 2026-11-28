# Kostka LBL – instalacja na iPhonie

1. Zainstaluj **Xcode** z App Store (jeśli jeszcze nie masz).
2. Kliknij dwukrotnie `KostkaLBL.xcodeproj`.
3. W Xcode: kliknij projekt **KostkaLBL** po lewej → zakładka **Signing & Capabilities** →
   **Team** → *Add an Account…* i zaloguj się swoim Apple ID (wystarczy darmowe konto) → wybierz „(Personal Team)”.
   Jeśli pojawi się błąd z Bundle Identifier – zmień końcówkę, np. `pl.kostkalbl.app.grzegorz`.
4. Podłącz iPhone kablem, odblokuj go i stuknij „Ufaj temu komputerowi”.
5. Na iPhonie włącz **Ustawienia → Prywatność i ochrona → Tryb dewelopera** (telefon się zrestartuje).
6. W Xcode u góry wybierz swój iPhone jako urządzenie docelowe i naciśnij **▶ (Cmd+R)**.
7. Przy pierwszym uruchomieniu: na iPhonie **Ustawienia → Ogólne → VPN i urządzenia zarządzane** →
   wybierz swój Apple ID → **Ufaj**.

Aplikacja działa w pełni offline. Z darmowym kontem Apple działa 7 dni – potem wystarczy
ponownie podłączyć telefon i nacisnąć ▶ w Xcode (płatne konto deweloperskie: 1 rok).
