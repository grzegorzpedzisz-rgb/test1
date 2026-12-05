"""Pętla agenta: zrzut ekranu -> OpenAI (narzędzie computer) -> akcja na iPhonie -> powtórz."""
from __future__ import annotations

import json
import time
from typing import Any

from openai import OpenAI

from config import Config
from device import IPhone
from safety import Blocked, Guard
from state import AgentState, StopRequested

INSTRUCTIONS = """Sterujesz prawdziwym iPhonem użytkownika. Każdy zrzut ekranu ma rozdzielczość
ekranu w punktach; współrzędne kliknięć podawaj w tym samym układzie.
- Gest „kliknięcie” = stuknięcie palcem. Przewijanie = scroll. Wpisywanie = type (najpierw stuknij w pole).
- Do otwierania aplikacji używaj funkcji open_app (bundle id), do linków i nawigacji open_url,
  do powrotu na ekran główny go_home. To szybsze i pewniejsze niż szukanie ikon.
  Przykładowe bundle id: Mapy com.apple.Maps, Safari com.apple.mobilesafari, Wiadomości com.apple.MobileSMS,
  Mail com.apple.mobilemail, Ustawienia com.apple.Preferences, Kalendarz com.apple.mobilecal,
  Muzyka com.apple.Music, Telefon com.apple.mobilephone, Aparat com.apple.camera,
  Google Maps com.google.Maps, YouTube com.google.ios.youtube, WhatsApp net.whatsapp.WhatsApp.
- Nigdy nie wpisuj haseł ani kodów, nie zatwierdzaj płatności, zakupów, przelewów ani usuwania danych
  bez wyraźnej prośby użytkownika — i nawet wtedy aplikacja poprosi go o potwierdzenie.
- Nie wysyłaj wiadomości ani e-maili do nikogo, kogo użytkownik nie wskazał.
- Gdy zadanie jest wykonane lub niemożliwe, przestań wywoływać narzędzia i krótko odpowiedz po polsku, co zrobiłeś."""

FUNCTION_TOOLS = [
    {
        "type": "function",
        "name": "open_app",
        "description": "Otwiera aplikację na iPhonie po jej bundle id.",
        "parameters": {
            "type": "object",
            "properties": {"bundle_id": {"type": "string"}},
            "required": ["bundle_id"],
            "additionalProperties": False,
        },
        "strict": True,
    },
    {
        "type": "function",
        "name": "open_url",
        "description": "Otwiera link lub URL scheme (np. https://..., maps://?daddr=..., comgooglemaps://?daddr=...&directionsmode=driving, tel:..., sms:...).",
        "parameters": {
            "type": "object",
            "properties": {"url": {"type": "string"}},
            "required": ["url"],
            "additionalProperties": False,
        },
        "strict": True,
    },
    {
        "type": "function",
        "name": "go_home",
        "description": "Wraca do ekranu głównego iPhone'a.",
        "parameters": {"type": "object", "properties": {}, "additionalProperties": False},
        "strict": True,
    },
]


def as_dict(obj: Any) -> dict:
    if isinstance(obj, dict):
        return obj
    if hasattr(obj, "model_dump"):
        return obj.model_dump(exclude_none=True)
    return dict(obj)


class Agent:
    def __init__(self, cfg: Config, phone: IPhone, state: AgentState) -> None:
        self.cfg = cfg
        self.phone = phone
        self.state = state
        self.guard = Guard(cfg, phone, state)
        self.client = OpenAI(api_key=cfg.openai_api_key) if cfg.openai_api_key else None

    # ---------------------------------------------------------------- akcje
    def run_action(self, action: dict) -> None:
        kind = action.get("type")
        x, y = action.get("x"), action.get("y")
        p = self.phone
        g = self.guard
        if kind in ("screenshot", None):
            return
        if kind == "wait":
            time.sleep(1.5)
            return
        if kind == "move":
            return  # na ekranie dotykowym nie ma kursora
        if kind == "click":
            if action.get("button") in ("right",):
                g.before_action("long_press", x, y); p.long_press(x, y)
            else:
                g.before_action("tap", x, y); p.tap(x, y)
        elif kind == "double_click":
            g.before_action("double_tap", x, y); p.double_tap(x, y)
        elif kind == "scroll":
            g.before_action("scroll")
            p.scroll(x or 0, y or 0, float(action.get("scroll_x", 0) or 0), float(action.get("scroll_y", 0) or 0))
        elif kind == "drag":
            path = action.get("path") or []
            if len(path) >= 2:
                a, b = as_dict(path[0]), as_dict(path[-1])
                g.before_action("swipe"); p.swipe(a["x"], a["y"], b["x"], b["y"], 0.5)
        elif kind == "type":
            g.before_action("type"); p.type_text(action.get("text", ""))
        elif kind == "keypress":
            keys = [k.upper() for k in action.get("keys", [])]
            g.before_action("key")
            if any(k in ("ENTER", "RETURN") for k in keys):
                p.press_enter()
            elif any(k in ("HOME", "META", "CMD", "SUPER") for k in keys):
                p.home()
            elif "BACKSPACE" in keys:
                p.type_text("\b")
            else:
                self.state.add_log(f"Pominięto klawisze {keys} (brak odpowiednika na iPhonie)")
        else:
            self.state.add_log(f"Nieznana akcja: {kind}")
        time.sleep(0.6)  # daj interfejsowi chwilę na animację

    def run_function(self, name: str, args: dict) -> str:
        if name == "open_app":
            self.guard.before_action("open_app")
            bundle = args["bundle_id"]
            if bundle.lower() in self.cfg.blocked_apps:
                return f"Aplikacja {bundle} jest zablokowana przez użytkownika."
            self.phone.open_app(bundle)
            return f"Otwarto {bundle}"
        if name == "open_url":
            self.guard.before_action("open_url")
            self.phone.open_url(args["url"])
            return f"Otwarto {args['url']}"
        if name == "go_home":
            self.guard.before_action("home")
            self.phone.home()
            return "Ekran główny"
        return f"Nieznana funkcja {name}"

    # ---------------------------------------------------------------- pętla
    def run(self, task: str) -> None:
        s = self.state
        s.task, s.step, s.actions, s.result = task, 0, 0, ""
        s.stop_event.clear()
        s.set_status("running")
        s.add_log(f"Nowe zadanie: {task}")
        try:
            if self.client is None:
                raise RuntimeError("Brak OPENAI_API_KEY w pliku .env na Macu.")
            self.phone.connect()
            tools = [{"type": "computer"}, *FUNCTION_TOOLS]
            first_shot = self.guard.safe_screenshot()
            response = self.client.responses.create(
                model=self.cfg.model,
                instructions=INSTRUCTIONS,
                tools=tools,
                truncation="auto",
                input=[{
                    "role": "user",
                    "content": [
                        {"type": "input_text", "text": task},
                        {"type": "input_image", "image_url": first_shot, "detail": "original"},
                    ],
                }],
            )
            while True:
                s.check_stop()
                s.step += 1
                if s.step > self.cfg.max_steps:
                    raise Blocked(f"Przekroczono limit {self.cfg.max_steps} kroków.")
                items = [as_dict(i) for i in response.output]
                for it in items:
                    if it.get("type") == "message":
                        for c in it.get("content", []):
                            if c.get("text"):
                                s.add_log(f"AI: {c['text'][:300]}")
                calls = [i for i in items if i.get("type") in ("computer_call", "function_call")]
                if not calls:
                    s.set_status("done", response.output_text or "Gotowe.")
                    s.add_log("Zadanie zakończone")
                    return
                outputs = []
                for call in calls:
                    if call["type"] == "function_call":
                        args = json.loads(call.get("arguments") or "{}")
                        s.add_log(f"Funkcja {call['name']} {args}")
                        try:
                            out = self.run_function(call["name"], args)
                        except Blocked as e:
                            out = f"ZABLOKOWANE: {e}"
                            s.add_log(out)
                        outputs.append({"type": "function_call_output", "call_id": call["call_id"], "output": out})
                        continue

                    # computer_call
                    checks = call.get("pending_safety_checks") or []
                    if checks:
                        msg = "; ".join(c.get("message", c.get("code", "")) for c in checks)
                        if not s.ask("confirm", f"OpenAI zgłasza ostrzeżenie: {msg}. Kontynuować?"):
                            raise Blocked("Użytkownik odrzucił ostrzeżenie bezpieczeństwa.")
                    actions = call.get("actions") or ([call["action"]] if call.get("action") else [])
                    for action in actions:
                        action = as_dict(action)
                        s.add_log(f"Akcja: {json.dumps(action, ensure_ascii=False)[:200]}")
                        try:
                            self.run_action(action)
                        except Blocked as e:
                            s.add_log(f"ZABLOKOWANE: {e}")
                            break
                    output = {
                        "type": "computer_call_output",
                        "call_id": call["call_id"],
                        "output": {
                            "type": "computer_screenshot",
                            "image_url": self.guard.safe_screenshot(),
                            "detail": "original",
                        },
                    }
                    if checks:
                        output["acknowledged_safety_checks"] = checks
                    outputs.append(output)

                response = self.client.responses.create(
                    model=self.cfg.model,
                    instructions=INSTRUCTIONS,
                    tools=tools,
                    truncation="auto",
                    previous_response_id=response.id,
                    input=outputs,
                )
        except StopRequested:
            s.set_status("stopped", "Zatrzymano przyciskiem STOP.")
        except Blocked as e:
            s.add_log(f"Zatrzymano przez zabezpieczenia: {e}")
            s.set_status("stopped", str(e))
        except Exception as e:  # noqa: BLE001
            s.add_log(f"Błąd: {e!r}")
            s.set_status("error", str(e))
