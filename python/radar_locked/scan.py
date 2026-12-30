"""Find beiged nations about to open up and estimate their loot."""
from __future__ import annotations

import time
from dataclasses import dataclass
from datetime import datetime, timezone

from . import core
from .api import Client
from .dnr import DnrList

# Order matters: matches the Rust `market_value` price vector (money first).
RESOURCES = ("money", "coal", "oil", "uranium", "iron", "bauxite", "lead",
             "gasoline", "munitions", "steel", "aluminum", "food")
WAR_TYPES = {"ORDINARY": 0, "ATTRITION": 1, "RAID": 2}
POLICIES = {"ATTRITION": 1, "PIRATE": 2}


@dataclass
class Target:
    nation_id: int
    name: str
    alliance: str
    score: float
    exit_unix: int
    loot: float | None
    inactive_days: float
    leader: str = ""
    alliance_id: int = 0
    alliance_rank: int = 0
    acronym: str = ""
    flag: str = ""
    alliance_flag: str = ""
    cities: int = 0
    soldiers: int = 0
    tanks: int = 0
    aircraft: int = 0
    ships: int = 0
    population: int = 0
    slots: int = 0
    odds: tuple[float, float, float] | None = None


def roll_odds(me: dict, t: "Target") -> tuple[float, float, float]:
    """Ground, air and naval chance of winning one roll against `t`."""
    n = lambda key: float(me.get(key) or 0)
    return (
        core.win_chance(core.ground_strength(n("soldiers"), n("tanks"), 0),
                        core.ground_strength(t.soldiers, t.tanks, t.population)),
        core.win_chance(core.air_strength(n("aircraft")), core.air_strength(t.aircraft)),
        core.win_chance(core.naval_strength(n("ships")), core.naval_strength(t.ships)),
    )


@dataclass
class Filters:
    min_loot: float = 8_000_000
    min_score: float | None = None
    max_score: float | None = None
    turns_ahead: int = 1
    only_unaligned: bool = True       # applicants and no alliance
    member_idle_days: float = 7       # used when only_unaligned is False
    skip_top_alliances: int = 30


def price_vector(data: dict) -> list[float]:
    rows = (data.get("tradeprices") or {}).get("data") or [{}]
    return [1.0] + [float(rows[0].get(r) or 0) for r in RESOURCES[1:]]


def idle_days(stamp: str | None, now: float) -> float:
    if not stamp:
        return 0.0
    try:
        seen = datetime.fromisoformat(stamp.replace("Z", "+00:00"))
    except ValueError:
        return 0.0
    if seen.tzinfo is None:
        seen = seen.replace(tzinfo=timezone.utc)
    return max(0.0, (now - seen.timestamp()) / 86400)


def defeats(nation: dict, prices: list[float]) -> list[tuple[float, str]]:
    """Plain-raid value and date of up to the two latest defeats."""
    me = str(nation["id"])
    wars = sorted(nation.get("recent") or [],
                  key=lambda w: w.get("end_date") or w.get("date") or "", reverse=True)
    found: list[tuple[float, str]] = []
    for war in wars:
        winner = str(war.get("winner_id") or "0")
        if winner == me:
            continue
        side = "attacker" if str(war.get("def_id")) == me else "defender"
        victory = next((a for a in reversed(war.get("attacks") or [])
                        if a.get("type") == "VICTORY" and str(a.get("victor")) != me), None)
        if victory is None and winner == "0":
            continue  # peace or expiry: not a defeat
        if victory is not None:
            amounts = [float(victory.get(f"{r}_looted") or 0) for r in RESOURCES]
            value = core.market_value(amounts, prices)
        else:
            value = float(war.get("att_money_looted" if side == "attacker" else "def_money_looted") or 0)
        looter = war.get(side) or {}
        found.append((core.loot_baseline(
            value,
            POLICIES.get(looter.get("war_policy"), 0),
            int(bool(looter.get("advanced_pirate_economy"))),
            WAR_TYPES.get(war.get("war_type"), 2),
            int(side == "attacker"),
        ), war.get("end_date") or war.get("date") or ""))
        if len(found) == 2:
            break
    return found


def last_loot(nation: dict, prices: list[float]) -> float | None:
    """What was taken in the latest defeat."""
    found = defeats(nation, prices)
    return found[0][0] if found else None


def estimate_loot(nation: dict, prices: list[float], now: float) -> float | None:
    """Expected loot today: same model as the app."""
    found = defeats(nation, prices)
    if not found:
        return None
    last, date = found[0]
    since = idle_days(date, now)
    if len(found) == 1:
        return core.loot_predict(last, 0, 0, since)
    prev, prev_date = found[1]
    return core.loot_predict(last, prev, max(0.0, idle_days(prev_date, now) - since), since)





def eligible(nation: dict, filters: Filters, dnr: DnrList, now: float) -> bool:
    turns = int(nation.get("beige_turns") or 0)
    if not 0 < turns <= filters.turns_ahead:
        return False
    alliance = nation.get("alliance") or {}
    alliance_id = int(nation.get("alliance_id") or 0)
    if dnr.blocks(int(nation["id"]), nation.get("nation_name") or "", alliance_id, alliance.get("name") or ""):
        return False
    if alliance_id and nation.get("alliance_position") != "APPLICANT":
        if filters.only_unaligned:
            return False
        rank = int(alliance.get("rank") or 0)
        if 0 < rank <= filters.skip_top_alliances:
            return False
        if idle_days(nation.get("last_active"), now) < filters.member_idle_days:
            return False
    return True


def scan(client: Client, filters: Filters, dnr: DnrList, now: float | None = None,
         me: dict | None = None) -> list[Target]:
    now = time.time() if now is None else now
    prices = price_vector(client.query("prices"))
    candidates, page = [], 1
    while page <= 20:
        result = client.query("beige", {"min": filters.min_score, "max": filters.max_score, "page": page})["nations"]
        own = int((me or {}).get("alliance_id") or 0)
        candidates += [n for n in result["data"]
                       if eligible(n, filters, dnr, now) and not (own and int(n.get("alliance_id") or 0) == own)]
        if not result["paginatorInfo"]["hasMorePages"]:
            break
        page += 1

    by_id = {int(n["id"]): n for n in candidates}
    ids = list(by_id)
    targets = []
    for start in range(0, len(ids), 25):
        data = client.query("wars", {"ids": ids[start:start + 25]})["nations"]["data"]
        for row in data:
            nation = by_id[int(row["id"])]
            loot = estimate_loot(row, prices, now)
            defending = sum(1 for w in row.get("active") or []
                            if str(w.get("def_id")) == str(row["id"]) and (w.get("turns_left") or 0) > 0)
            if defending >= 3 or (filters.min_loot and (loot or 0) < filters.min_loot):
                continue
            alliance = nation.get("alliance") or {}
            target = Target(
                nation_id=int(nation["id"]),
                name=nation.get("nation_name") or "?",
                alliance=alliance.get("name") or "No alliance",
                score=float(nation.get("score") or 0),
                exit_unix=core.exit_unix(int(now), int(nation["beige_turns"])),
                loot=loot,
                inactive_days=idle_days(nation.get("last_active"), now),
                leader=nation.get("leader_name") or "?",
                alliance_id=int(nation.get("alliance_id") or 0),
                alliance_rank=int(alliance.get("rank") or 0),
                acronym=alliance.get("acronym") or "",
                flag=nation.get("flag") or "",
                alliance_flag=alliance.get("flag") or "",
                cities=int(nation.get("num_cities") or 0),
                soldiers=int(nation.get("soldiers") or 0),
                tanks=int(nation.get("tanks") or 0),
                aircraft=int(nation.get("aircraft") or 0),
                ships=int(nation.get("ships") or 0),
                population=int(nation.get("population") or 0),
                slots=defending,
            )
            if me:
                target.odds = roll_odds(me, target)
            targets.append(target)
    return sorted(targets, key=lambda t: (t.exit_unix, -(t.loot or 0)))
