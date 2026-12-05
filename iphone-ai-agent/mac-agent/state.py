"""Wspólny stan agenta: status, dziennik, STOP i potwierdzenia od użytkownika."""
from __future__ import annotations

import threading
import time
from dataclasses import dataclass, field


class StopRequested(Exception):
    """Użytkownik nacisnął STOP."""


@dataclass
class PendingQuestion:
    kind: str  # "confirm" (tak/nie) albo "manual" (zrób to sam i naciśnij Kontynuuj)
    message: str
    created: float = field(default_factory=time.time)


class AgentState:
    def __init__(self) -> None:
        self._lock = threading.Lock()
        self.status = "idle"  # idle | running | waiting | done | error | stopped
        self.task = ""
        self.step = 0
        self.actions = 0
        self.result = ""
        self.log: list[dict] = []
        self.question: PendingQuestion | None = None
        self._answer: bool | None = None
        self._answer_event = threading.Event()
        self.stop_event = threading.Event()

    # --- dziennik ---
    def add_log(self, text: str) -> None:
        with self._lock:
            self.log.append({"t": time.time(), "text": text})
            self.log = self.log[-80:]
        print(f"[agent] {text}", flush=True)

    def set_status(self, status: str, result: str | None = None) -> None:
        with self._lock:
            self.status = status
            if result is not None:
                self.result = result

    # --- STOP ---
    def request_stop(self) -> None:
        self.stop_event.set()
        self.answer(False)  # odblokuj ewentualne oczekiwanie na potwierdzenie
        self.add_log("STOP naciśnięty przez użytkownika")

    def resume(self) -> None:
        self.stop_event.clear()
        self.add_log("Wznowiono — agent może znów działać")

    def check_stop(self) -> None:
        if self.stop_event.is_set():
            raise StopRequested()

    # --- pytania do użytkownika (odpowiedź z aplikacji na iPhonie) ---
    def ask(self, kind: str, message: str, timeout: float = 300) -> bool:
        with self._lock:
            self.question = PendingQuestion(kind, message)
            self._answer = None
            self._answer_event.clear()
            previous = self.status
            self.status = "waiting"
        self.add_log(f"Czekam na Ciebie: {message}")
        answered = self._answer_event.wait(timeout)
        with self._lock:
            result = bool(self._answer) if answered else False
            self.question = None
            if self.status == "waiting":
                self.status = previous
        self.check_stop()
        return result

    def answer(self, approve: bool) -> None:
        with self._lock:
            self._answer = approve
        self._answer_event.set()

    # --- dla API ---
    def snapshot(self) -> dict:
        with self._lock:
            return {
                "status": self.status,
                "task": self.task,
                "step": self.step,
                "actions": self.actions,
                "result": self.result,
                "stopped": self.stop_event.is_set(),
                "question": None
                if self.question is None
                else {"kind": self.question.kind, "message": self.question.message},
                "log": self.log[-30:],
            }


state = AgentState()
