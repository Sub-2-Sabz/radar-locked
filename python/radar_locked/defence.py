"""Tell the Discord channel about wars declared on you since the last run."""
from __future__ import annotations

from datetime import datetime, timezone

from .discord import NATION, clean

# The scheduled run is every two hours; a little slack covers late starts.
WINDOW_SECONDS = 125 * 60


def _stamp(text: str) -> float | None:
    try:
        when = datetime.fromisoformat(text.replace("Z", "+00:00"))
    except ValueError:
        return None
    return when.replace(tzinfo=when.tzinfo or timezone.utc).timestamp()


def new_attacks(nation: dict, now: float) -> dict | None:
    """A webhook message for recent incoming wars, or None."""
    lines = []
    for war in nation.get("wars") or []:
        started = _stamp(war.get("date") or "")
        if str(war.get("def_id")) != str(nation.get("id")) or started is None or now - started > WINDOW_SECONDS:
            continue
        attacker = war.get("attacker") or {}
        units = " / ".join(f"{int(attacker.get(k) or 0):,}" for k in ("soldiers", "tanks", "aircraft", "ships"))
        lines.append(f"**[{clean(attacker.get('nation_name') or '?')}]({NATION.format(int(war['att_id']))})** "
                     f"declared <t:{int(started)}:R> · soldiers / tanks / air / ships: {units}")
    if not lines:
        return None
    return {
        "username": "Radar Locked",
        "allowed_mentions": {"parse": []},
        "embeds": [{"title": "🚨 You are under attack", "description": "\n".join(lines)[:4000], "color": 0xFF5D73}],
    }
