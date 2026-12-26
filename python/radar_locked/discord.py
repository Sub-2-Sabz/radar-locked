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


NATION = "https://politicsandwar.com/nation/id={}"
ALLIANCE = "https://politicsandwar.com/alliance/id={}"
# Discord allows 10 embeds and 6000 characters of embed text per message.
MAX_EMBEDS, MAX_CHARS = 10, 5500


def _web(url: str) -> bool:
    return url.startswith("https://") and len(url) < 500


def embed(t: Target) -> dict:
    """Rich card for one target. Same layout as `app/lib/services/discord.dart`."""
    second = core.declare_ms(t.exit_unix) // 1000
    links = [f"[⚔️ Declare]({DECLARE.format(t.nation_id)})", f"[🏳️ Nation]({NATION.format(t.nation_id)})"]
    author = {"name": "No alliance"}
    if t.alliance_id:
        links.append(f"[🛡️ Alliance]({ALLIANCE.format(t.alliance_id)})")
        tag = f"[{clean(t.acronym)}] " if t.acronym else ""
        rank = f" · #{t.alliance_rank}" if t.alliance_rank > 0 else ""
        author = {"name": f"{tag}{clean(t.alliance)}{rank}", "url": ALLIANCE.format(t.alliance_id)}
        if _web(t.alliance_flag):
            author["icon_url"] = t.alliance_flag
    fields = [
        ("Leader", clean(t.leader)), ("Score", f"{t.score:,.0f}"), ("Cities", str(t.cities)),
        ("🪖 Soldiers", f"{t.soldiers:,}"), ("🛞 Tanks", f"{t.tanks:,}"), ("✈️ Aircraft", f"{t.aircraft:,}"),
        ("🚢 Ships", f"{t.ships:,}"), ("Defence slots", f"{t.slots}/3"), ("Inactive", f"{t.inactive_days:.1f} d"),
    ]
    if t.odds:
        fields.append(("Roll odds (ground · air · naval)", " · ".join(f"{p:.0%}" for p in t.odds)))
    card = {
        "author": author,
        "title": f"📡 {clean(t.name)}",
        "url": NATION.format(t.nation_id),
        "description": f"**{money(t.loot)}** estimated loot\nDeclare <t:{second}:T> (<t:{second}:R>)\n"
                       + " · ".join(links),
        "color": 0xFFC857 if (t.loot or 0) >= 20e6 else 0x3CF614,
        "fields": [{"name": n, "value": v, "inline": True} for n, v in fields],
        "footer": {"text": "Radar Locked"},
    }
    if _web(t.flag):
        card["thumbnail"] = {"url": t.flag}
    return card


def embed_size(card: dict) -> int:
    """Characters that count towards Discord's per-message limit."""
    return (len(card["title"]) + len(card["description"]) + len(card["author"]["name"])
            + len(card["footer"]["text"]) + sum(len(f["name"]) + len(f["value"]) for f in card["fields"]))


def build_messages(targets: list[Target], limit: int = 20) -> list[dict]:
    messages, cards, used = [], [], 0

    def flush():
        messages.append({"username": "Radar Locked", "allowed_mentions": {"parse": []}, "embeds": cards})

    for t in targets[:limit]:
        card = embed(t)
        size = embed_size(card)
        if cards and (len(cards) == MAX_EMBEDS or used + size > MAX_CHARS):
            flush()
            cards, used = [], 0
        cards.append(card)
        used += size
    if cards:
        flush()
    if messages:
        total = min(len(targets), limit)
        messages[0]["content"] = f"📡 **{total}** target{'s' if total != 1 else ''} leaving beige next turn"
    return messages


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
