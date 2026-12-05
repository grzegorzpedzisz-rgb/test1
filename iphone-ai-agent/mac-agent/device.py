"""Sterowanie fizycznym iPhonem przez Appium + WebDriverAgent (XCUITest).

Wszystkie współrzędne są w PUNKTACH ekranu (np. 0..430 x 0..932 dla iPhone'a 15 Pro Max).
Zrzuty ekranu są skalowane do tej samej rozdzielczości, więc współrzędne zwracane przez
model AI można przekazać bezpośrednio do tap()/swipe().
"""
from __future__ import annotations

import base64
import io
import threading
import time

from appium import webdriver
from appium.options.ios import XCUITestOptions
from appium.webdriver.common.appiumby import AppiumBy
from PIL import Image

from config import Config


class IPhone:
    def __init__(self, cfg: Config) -> None:
        self.cfg = cfg
        self._driver = None
        self._lock = threading.RLock()
        self.width = 0
        self.height = 0

    # ------------------------------------------------------------------ sesja
    def connect(self):
        with self._lock:
            if self._driver is not None:
                try:
                    self._driver.get_window_size()
                    return self._driver
                except Exception:
                    self._driver = None
            opts = XCUITestOptions()
            opts.platform_name = "iOS"
            opts.automation_name = "XCUITest"
            if self.cfg.udid:
                opts.udid = self.cfg.udid
            if self.cfg.team_id:
                opts.xcode_org_id = self.cfg.team_id
                opts.xcode_signing_id = "Apple Development"
            if self.cfg.wda_bundle_id:
                opts.updated_wda_bundle_id = self.cfg.wda_bundle_id
            opts.set_capability("appium:newCommandTimeout", 3600)
            opts.set_capability("appium:wdaLaunchTimeout", 240000)
            opts.set_capability("appium:showXcodeLog", False)
            self._driver = webdriver.Remote(self.cfg.appium_url, options=opts)
            size = self._driver.get_window_size()
            self.width, self.height = int(size["width"]), int(size["height"])
            return self._driver

    @property
    def driver(self):
        return self.connect()

    def _mobile(self, command: str, args: dict | None = None):
        with self._lock:
            return self.driver.execute_script(f"mobile: {command}", args or {})

    # ------------------------------------------------------------ odczyt ekranu
    def screenshot_png(self) -> bytes:
        """Zrzut ekranu przeskalowany do rozdzielczości w punktach."""
        with self._lock:
            raw = self.driver.get_screenshot_as_png()
        img = Image.open(io.BytesIO(raw))
        if self.width and img.width != self.width:
            img = img.resize((self.width, self.height), Image.LANCZOS)
        buf = io.BytesIO()
        img.convert("RGB").save(buf, format="PNG", optimize=True)
        return buf.getvalue()

    def screenshot_data_url(self) -> str:
        return "data:image/png;base64," + base64.b64encode(self.screenshot_png()).decode()

    def active_bundle_id(self) -> str:
        try:
            info = self._mobile("activeAppInfo")
            return str(info.get("bundleId", ""))
        except Exception:
            return ""

    def has_secure_field(self) -> bool:
        """Czy na ekranie jest pole hasła (XCUIElementTypeSecureTextField)."""
        with self._lock:
            try:
                return bool(self.driver.find_elements(AppiumBy.CLASS_NAME, "XCUIElementTypeSecureTextField"))
            except Exception:
                return False

    def sensitive_buttons(self, words: list[str]) -> list[dict]:
        """Przyciski, których etykieta zawiera wrażliwe słowa (płatność, zakup, usuwanie...)."""
        if not words:
            return []
        conditions = " OR ".join(
            f"label CONTAINS[cd] '{w.replace(chr(39), '')}'" for w in words
        )
        predicate = f"type == 'XCUIElementTypeButton' AND ({conditions})"
        found = []
        with self._lock:
            try:
                for el in self.driver.find_elements(AppiumBy.IOS_PREDICATE, predicate):
                    rect = el.rect
                    found.append({"label": el.get_attribute("label") or "", **rect})
            except Exception:
                pass
        return found

    # ------------------------------------------------------------------ akcje
    def _clamp(self, x: float, y: float) -> tuple[float, float]:
        return (max(1, min(float(x), self.width - 1)), max(1, min(float(y), self.height - 1)))

    def tap(self, x: float, y: float) -> None:
        x, y = self._clamp(x, y)
        self._mobile("tap", {"x": x, "y": y})

    def double_tap(self, x: float, y: float) -> None:
        x, y = self._clamp(x, y)
        self._mobile("doubleTap", {"x": x, "y": y})

    def long_press(self, x: float, y: float, seconds: float = 1.0) -> None:
        x, y = self._clamp(x, y)
        self._mobile("touchAndHold", {"x": x, "y": y, "duration": seconds})

    def swipe(self, x1: float, y1: float, x2: float, y2: float, seconds: float = 0.3) -> None:
        x1, y1 = self._clamp(x1, y1)
        x2, y2 = self._clamp(x2, y2)
        self._mobile(
            "dragFromToForDuration",
            {"fromX": x1, "fromY": y1, "toX": x2, "toY": y2, "duration": seconds},
        )

    def scroll(self, x: float, y: float, dx: float, dy: float) -> None:
        """Przewiń treść o (dx, dy). dy > 0 = w dół (palec przesuwa się w górę)."""
        limit_y, limit_x = self.height * 0.6, self.width * 0.6
        dy = max(-limit_y, min(dy, limit_y))
        dx = max(-limit_x, min(dx, limit_x))
        if not x or not y:
            x, y = self.width / 2, self.height / 2
        self.swipe(x, y, x - dx, y - dy, 0.25)

    def type_text(self, text: str) -> None:
        with self._lock:
            try:
                self.driver.switch_to.active_element.send_keys(text)
                return
            except Exception:
                pass
            # Zapas: wpisz w pierwsze widoczne pole tekstowe
            fields = self.driver.find_elements(
                AppiumBy.IOS_PREDICATE,
                "type IN {'XCUIElementTypeTextField','XCUIElementTypeSearchField','XCUIElementTypeTextView'}",
            )
            if not fields:
                raise RuntimeError("Brak aktywnego pola tekstowego — najpierw stuknij w pole.")
            fields[0].send_keys(text)

    def press_enter(self) -> None:
        self.type_text("\n")

    def home(self) -> None:
        self._mobile("pressButton", {"name": "home"})

    def open_app(self, bundle_id: str) -> None:
        self._mobile("launchApp", {"bundleId": bundle_id})
        time.sleep(1.0)

    def open_url(self, url: str) -> None:
        self._mobile("deepLink", {"url": url})
        time.sleep(1.0)
