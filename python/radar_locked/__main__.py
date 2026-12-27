"""Entry point for the scheduled GitHub Actions alert: `python -m radar_locked`."""
from __future__ import annotations

import os
import sys
import time
import urllib.request

from . import core
from .api import Client
from .discord import build_messages, post
from .dnr import DnrList
from .defence import new_attacks
from .scan import Filters, scan


def _number(name: str, default):
    value = os.getenv(name, "").strip()
    return float(value) if value else default


def load_dnr() -> DnrList:
    text = os.getenv("DNR_TEXT", "")
    if url := os.getenv("DNR_URL", "").strip():
        if not url.startswith("https://"):
            raise RuntimeError("DNR_URL must start with https://")
        try:
            with urllib.request.urlopen(url, timeout=30) as response:
                body = response.read().decode("utf-8-sig")
            if body.lstrip().startswith("<"):
                raise ValueError("a web page, not the raw text file")
            text += "\n" + body
        except Exception as error:
            # Fail closed: alerting without the list could name a protected nation.
            raise RuntimeError(f"Could not load the do-not-raid list ({type(error).__name__})") from None
    return DnrList.parse(text)


def main() -> int:
    key = os.getenv("PNW_API_KEY", "").strip()
    webhook = os.getenv("DISCORD_WEBHOOK", "").strip()
    if not key or not webhook:
        print("Set the PNW_API_KEY and DISCORD_WEBHOOK secrets to enable alerts.")
        return 0
    filters = Filters(
        min_loot=_number("MIN_LOOT", 8_000_000),
        min_score=_number("MIN_SCORE", None),
        max_score=_number("MAX_SCORE", None),
        only_unaligned=os.getenv("INCLUDE_MEMBERS", "").lower() != "true",
    )
    # A late run can land just after a turn change, when beige counts are stale.
    while core.is_provisional(int(time.time())):
        time.sleep(30)
    client = Client(key)
    dnr = load_dnr()
    me = (client.query("me").get("me") or {}).get("nation")
    targets = scan(client, filters, dnr, me=me)
    for number, message in enumerate(build_messages(targets)):
        if number:
            time.sleep(1)  # stay under the webhook rate limit
        post(webhook, message)
    print(f"Alerted {len(targets)} target(s).")
    if me and os.getenv("DEFENCE", "").lower() != "false":
        rows = client.query("defence", {"ids": [int(me["id"])]})["nations"]["data"]
        if rows and (message := new_attacks(rows[0], time.time())):
            post(webhook, message)
            print("Sent an under-attack alert.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
