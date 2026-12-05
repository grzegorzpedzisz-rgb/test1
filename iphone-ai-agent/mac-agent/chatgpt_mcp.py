"""Serwer MCP: pozwala ChatGPT (tryb deweloperski, własny konektor) sterować iPhonem.

ChatGPT sam decyduje, co kliknąć — wywołuje narzędzia poniżej. Działają te same
zabezpieczenia co w aplikacji: STOP, limit akcji, zablokowane aplikacje, brak zrzutów
ekranów z hasłem i brak klikania przycisków płatności (te musisz nacisnąć sam).
"""
from __future__ import annotations

from mcp.server.mcpserver import Image, MCPServer
from mcp.server.transport_security import TransportSecuritySettings

from config import Config
from device import IPhone
from safety import Blocked, Guard
from state import AgentState, StopRequested


def build_mcp_app(cfg: Config, phone: IPhone, state: AgentState):
    guard = Guard(cfg, phone, state)
    server = MCPServer(
        name="iphone-control",
        instructions=(
            "Narzędzia sterują prawdziwym iPhonem użytkownika. Zawsze zacznij od get_screen, "
            "współrzędne podawaj w punktach ekranu (takich jak rozmiar zrzutu). Po każdej akcji "
            "sprawdź efekt przez get_screen. Do otwierania aplikacji używaj open_app, do linków open_url. "
            "Nie wpisuj haseł i nie zatwierdzaj płatności."
        ),
    )

    def run(kind: str, fn, x=None, y=None) -> str:
        try:
            phone.connect()
            guard.before_action(kind, x, y, interactive=False)
            fn()
            state.add_log(f"[ChatGPT] {kind} {'' if x is None else (round(x), round(y))}")
            return "OK. Sprawdź wynik przez get_screen."
        except StopRequested:
            return "Użytkownik nacisnął STOP. Nie wykonuj więcej akcji, dopóki nie naciśnie Wznów."
        except Blocked as e:
            return f"ZABLOKOWANE: {e}"

    @server.tool(description="Zrzut ekranu iPhone'a (PNG, w punktach). Zawiera też rozmiar ekranu.")
    def get_screen() -> list:
        try:
            phone.connect()
            data_url = guard.safe_screenshot(interactive=False)
        except StopRequested:
            return ["Użytkownik nacisnął STOP."]
        except Blocked as e:
            return [f"ZABLOKOWANE: {e}"]
        import base64
        png = base64.b64decode(data_url.split(",", 1)[1])
        return [f"Ekran {phone.width}x{phone.height} pkt, aplikacja: {phone.active_bundle_id()}",
                Image(data=png, format="png")]

    @server.tool(description="Stuknięcie w punkt (x, y) w punktach ekranu.")
    def tap(x: float, y: float) -> str:
        return run("tap", lambda: phone.tap(x, y), x, y)

    @server.tool(description="Długie przytrzymanie w punkcie (x, y).")
    def long_press(x: float, y: float, seconds: float = 1.0) -> str:
        return run("long_press", lambda: phone.long_press(x, y, seconds), x, y)

    @server.tool(description="Przeciągnięcie palcem z (x1,y1) do (x2,y2). Do przewijania: przeciągnij w górę, aby przewinąć w dół.")
    def swipe(x1: float, y1: float, x2: float, y2: float) -> str:
        return run("swipe", lambda: phone.swipe(x1, y1, x2, y2))

    @server.tool(description="Wpisuje tekst w aktywne pole (najpierw stuknij w pole). Dodaj \\n, aby nacisnąć Enter.")
    def type_text(text: str) -> str:
        return run("type", lambda: phone.type_text(text))

    @server.tool(description="Powrót do ekranu głównego.")
    def go_home() -> str:
        return run("home", phone.home)

    @server.tool(description="Otwiera aplikację po bundle id, np. com.apple.Maps, com.apple.mobilesafari, com.apple.MobileSMS, com.apple.Preferences, com.google.Maps.")
    def open_app(bundle_id: str) -> str:
        if bundle_id.lower() in cfg.blocked_apps:
            return f"ZABLOKOWANE: {bundle_id} jest na liście zablokowanych aplikacji."
        return run("open_app", lambda: phone.open_app(bundle_id))

    @server.tool(description="Otwiera URL lub URL scheme (https://, maps://?daddr=..., comgooglemaps://?daddr=...&directionsmode=driving, tel:, sms:).")
    def open_url(url: str) -> str:
        return run("open_url", lambda: phone.open_url(url))

    allowed = ["127.0.0.1:*", "localhost:*"]
    if cfg.mcp_public_host:
        allowed += [cfg.mcp_public_host, f"{cfg.mcp_public_host}:*"]
    security = TransportSecuritySettings(enable_dns_rebinding_protection=True, allowed_hosts=allowed,
                                         allowed_origins=["https://chatgpt.com", "https://chat.openai.com"])
    # Tajny token w ścieżce: bez niego nikt nie trafi w endpoint.
    return server.streamable_http_app(streamable_http_path=f"/{cfg.token}/mcp", transport_security=security)
