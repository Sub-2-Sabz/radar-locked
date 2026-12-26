"""Format targets and post them to a Discord webhook."""
from __future__ import annotations

import json
import urllib.request

from . import core
from .scan import Target

DECLARE = "https://politicsandwar.com/nation/war/declare/id={}"


def money(value: float | None) -> str:
    if value is None:
        return "unknown"
    for limit, suffix in ((1e9, "B"), (1e6, "M"), (1e3, "K")):
        if value >= limit:
            return f"${value / limit:.1f}{suffix}"
    return f"${value:.0f}"


def clean(text: str) -> str:
    """Player-chosen names must not inject links, pings or formatting."""
    return "".join(ch for ch in text if ch not in "[]()*_`~|<>@\\").strip()[:40] or "?"


def build_messages(targets: list[Target], limit: int = 20) -> list[dict]:
    lines = []
    for t in targets[:limit]:
        second = core.declare_ms(t.exit_unix) // 1000
        lines.append(
            f"**{money(t.loot)}** · [{clean(t.name)}]({DECLARE.format(t.nation_id)}) · "
            f"{clean(t.alliance)} · score {t.score:,.0f} · declare <t:{second}:T> (<t:{second}:R>)"
        )
    messages, chunk = [], ""
    for line in lines:
        if chunk and len(chunk) + len(line) + 1 > 4000:
            messages.append(chunk)
            chunk = ""
        chunk += line + "\n"
    if chunk:
        messages.append(chunk)
    return [{
        "username": "Radar Locked",
        "allowed_mentions": {"parse": []},
        "embeds": [{"title": "📡 Leaving beige next turn", "description": m, "color": 0x3CF614}],
    } for m in messages]


def post(webhook: str, message: dict, opener=urllib.request.urlopen) -> None:
    try:
        request = urllib.request.Request(
            webhook, data=json.dumps(message).encode(),
            headers={"Content-Type": "application/json", "User-Agent": "radar-locked"},
        )
        with opener(request, timeout=30):
            pass
    except Exception as error:  # the webhook URL is a secret: never echo it
        raise RuntimeError(f"Discord post failed ({type(error).__name__})") from None
