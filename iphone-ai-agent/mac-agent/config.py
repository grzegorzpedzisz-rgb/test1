"""Konfiguracja agenta wczytywana z pliku .env."""
from __future__ import annotations

import os
import secrets
from dataclasses import dataclass, field
from pathlib import Path

from dotenv import load_dotenv

BASE_DIR = Path(__file__).resolve().parent
load_dotenv(BASE_DIR / ".env")


def _list(name: str, default: str = "") -> list[str]:
    raw = os.getenv(name, default)
    return [item.strip().lower() for item in raw.split(",") if item.strip()]


def _load_token() -> str:
    token = os.getenv("AGENT_TOKEN", "").strip()
    if token:
        return token
    token_file = BASE_DIR / ".token"
    if token_file.exists():
        return token_file.read_text().strip()
    token = secrets.token_urlsafe(24)
    token_file.write_text(token)
    token_file.chmod(0o600)
    return token


@dataclass
class Config:
    openai_api_key: str = field(default_factory=lambda: os.getenv("OPENAI_API_KEY", ""))
    model: str = field(default_factory=lambda: os.getenv("OPENAI_MODEL", "gpt-6.2-sol"))
    udid: str = field(default_factory=lambda: os.getenv("IPHONE_UDID", ""))
    team_id: str = field(default_factory=lambda: os.getenv("APPLE_TEAM_ID", ""))
    wda_bundle_id: str = field(default_factory=lambda: os.getenv("WDA_BUNDLE_ID", ""))
    appium_url: str = field(default_factory=lambda: os.getenv("APPIUM_URL", "http://127.0.0.1:4723"))
    server_port: int = field(default_factory=lambda: int(os.getenv("SERVER_PORT", "8765")))
    token: str = field(default_factory=_load_token)
    max_steps: int = field(default_factory=lambda: int(os.getenv("MAX_STEPS", "40")))
    max_actions: int = field(default_factory=lambda: int(os.getenv("MAX_ACTIONS", "120")))
    blocked_apps: list[str] = field(default_factory=lambda: _list("BLOCKED_APPS"))
    sensitive_words: list[str] = field(default_factory=lambda: _list("SENSITIVE_WORDS"))
    enable_mcp: bool = field(default_factory=lambda: os.getenv("ENABLE_CHATGPT_MCP", "false").lower() == "true")
    mcp_port: int = field(default_factory=lambda: int(os.getenv("MCP_PORT", "8766")))
    mcp_public_host: str = field(default_factory=lambda: os.getenv("MCP_PUBLIC_HOST", "").strip())


config = Config()
