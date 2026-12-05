"""Zabezpieczenia wspólne dla pętli AI i dla sterowania z ChatGPT (MCP).

- STOP z aplikacji na iPhonie przerywa wszystko natychmiast,
- limit liczby akcji,
- zablokowane aplikacje (np. bankowe) — agent nie widzi ich ekranu i nie klika,
- ekran z polem hasła NIE jest wysyłany do AI; hasło wpisujesz sam,
- stuknięcie w przycisk płatności/zakupu/usuwania wymaga potwierdzenia na iPhonie.
"""
from __future__ import annotations

from config import Config
from device import IPhone
from state import AgentState


class Blocked(Exception):
    """Akcja zablokowana przez zabezpieczenia."""


class Guard:
    def __init__(self, cfg: Config, phone: IPhone, state: AgentState) -> None:
        self.cfg = cfg
        self.phone = phone
        self.state = state

    def _check_app(self) -> None:
        bundle = self.phone.active_bundle_id().lower()
        if bundle and bundle in self.cfg.blocked_apps:
            self.phone.home()
            raise Blocked(f"Aplikacja {bundle} jest na liście zablokowanych. Wróciłem do ekranu głównego.")

    def before_action(self, kind: str, x: float | None = None, y: float | None = None,
                      interactive: bool = True) -> None:
        self.state.check_stop()
        if self.state.actions >= self.cfg.max_actions:
            raise Blocked(f"Osiągnięto limit {self.cfg.max_actions} akcji. Naciśnij Wznów w aplikacji, aby kontynuować.")
        self._check_app()
        if kind in {"tap", "double_tap", "long_press"} and x is not None and y is not None:
            for btn in self.phone.sensitive_buttons(self.cfg.sensitive_words):
                inside = (btn["x"] <= x <= btn["x"] + btn["width"]
                          and btn["y"] <= y <= btn["y"] + btn["height"])
                if not inside:
                    continue
                msg = f"Agent chce nacisnąć „{btn['label']}”. Pozwolić?"
                if not interactive:
                    raise Blocked(f"Przycisk „{btn['label']}” wymaga, żeby użytkownik nacisnął go sam na iPhonie.")
                if not self.state.ask("confirm", msg):
                    raise Blocked(f"Użytkownik nie zgodził się na „{btn['label']}”.")
        self.state.actions += 1

    def safe_screenshot(self, interactive: bool = True) -> str:
        """Zwraca zrzut jako data URL albo zgłasza Blocked, jeśli ekranu nie wolno wysłać do AI."""
        self.state.check_stop()
        self._check_app()
        for _ in range(3):
            if not self.phone.has_secure_field():
                return self.phone.screenshot_data_url()
            if not interactive:
                raise Blocked("Na ekranie jest pole hasła — zrzut nie zostanie wysłany. "
                              "Użytkownik musi wpisać hasło sam na iPhonie.")
            ok = self.state.ask("manual", "Na ekranie jest pole hasła. Wpisz je sam (lub zamknij ten ekran) "
                                          "i naciśnij Kontynuuj. Ekran nie zostanie wysłany do AI.")
            if not ok:
                raise Blocked("Przerwano na ekranie z hasłem.")
        raise Blocked("Pole hasła nadal widoczne — przerywam.")
