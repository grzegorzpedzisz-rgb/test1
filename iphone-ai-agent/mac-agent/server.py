"""Serwer na Macu: API dla aplikacji iPhone (+ opcjonalnie serwer MCP dla ChatGPT).

Uruchom:  python server.py
"""
from __future__ import annotations

import asyncio
import socket
import threading

import uvicorn
from fastapi import Depends, FastAPI, Header, HTTPException
from pydantic import BaseModel

from agent_loop import Agent
from config import config
from device import IPhone
from state import state

phone = IPhone(config)
agent = Agent(config, phone, state)
_worker: threading.Thread | None = None

app = FastAPI(title="iPhone AI Agent")


def auth(authorization: str = Header(default="")) -> None:
    if authorization != f"Bearer {config.token}":
        raise HTTPException(status_code=401, detail="Zły token")


class TaskIn(BaseModel):
    text: str


class AnswerIn(BaseModel):
    approve: bool


@app.get("/health")
def health() -> dict:
    return {"ok": True}


@app.get("/status", dependencies=[Depends(auth)])
def status() -> dict:
    return state.snapshot()


@app.post("/task", dependencies=[Depends(auth)])
def start_task(body: TaskIn) -> dict:
    global _worker
    if _worker is not None and _worker.is_alive():
        raise HTTPException(status_code=409, detail="Agent już wykonuje zadanie. Naciśnij STOP.")
    text = body.text.strip()
    if not text:
        raise HTTPException(status_code=400, detail="Puste polecenie")
    _worker = threading.Thread(target=agent.run, args=(text,), daemon=True)
    _worker.start()
    return {"ok": True}


@app.post("/stop", dependencies=[Depends(auth)])
def stop() -> dict:
    state.request_stop()
    return {"ok": True}


@app.post("/resume", dependencies=[Depends(auth)])
def resume() -> dict:
    state.actions = 0
    state.resume()
    if state.status in ("stopped", "error"):
        state.set_status("idle")
    return {"ok": True}


@app.post("/answer", dependencies=[Depends(auth)])
def answer(body: AnswerIn) -> dict:
    state.answer(body.approve)
    return {"ok": True}


def local_ip() -> str:
    try:
        with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as s:
            s.connect(("10.255.255.255", 1))
            return s.getsockname()[0]
    except OSError:
        return "127.0.0.1"


async def main() -> None:
    ip = local_ip()
    print("=" * 64)
    print(" iPhone AI Agent — serwer działa")
    print(f"  Adres dla aplikacji na iPhonie:  http://{ip}:{config.server_port}")
    print(f"  Token:                           {config.token}")
    servers = [uvicorn.Server(uvicorn.Config(app, host="0.0.0.0", port=config.server_port, log_level="warning"))]
    if config.enable_mcp:
        from chatgpt_mcp import build_mcp_app

        mcp_app = build_mcp_app(config, phone, state)
        host = config.mcp_public_host or "<adres-tunelu>"
        print(f"  ChatGPT MCP (lokalnie):          http://127.0.0.1:{config.mcp_port}/{config.token}/mcp")
        print(f"  URL do konektora w ChatGPT:      https://{host}/{config.token}/mcp")
        servers.append(uvicorn.Server(uvicorn.Config(mcp_app, host="127.0.0.1", port=config.mcp_port, log_level="warning")))
    print("  Token traktuj jak hasło. Ctrl+C kończy.")
    print("=" * 64, flush=True)
    await asyncio.gather(*(s.serve() for s in servers))


if __name__ == "__main__":
    asyncio.run(main())
