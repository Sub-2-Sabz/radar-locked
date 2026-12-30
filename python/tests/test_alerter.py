import io
import json
import unittest
import urllib.error
from pathlib import Path

from radar_locked import core
from radar_locked.api import ApiError, Client, QUERIES
from radar_locked.defence import new_attacks
from radar_locked.discord import build_messages, clean, embed, embed_size, money
from radar_locked.dnr import DnrList
from radar_locked.scan import Filters, Target, eligible, estimate_loot, last_loot, scan

ROOT = Path(__file__).resolve().parents[2]
NOW = 1_798_243_200 + 5 * 3600  # 2026-12-26 05:00 UTC
PRICES = [1.0] + [100.0] * 11


def nation(**extra):
    base = {"id": "7", "nation_name": "Test", "alliance_id": "0", "alliance_position": "NOALLIANCE",
            "alliance": None, "beige_turns": 1, "score": 1000, "last_active": "2026-12-01T00:00:00+00:00"}
    return {**base, **extra}


def defeat(**extra):
    war = {"date": "2026-12-20", "end_date": "2026-12-22", "war_type": "RAID", "winner_id": "9",
           "att_id": "9", "def_id": "7", "attacker": {"war_policy": "PIRATE"}, "defender": {},
           "attacks": [{"type": "VICTORY", "victor": "9", "money_looted": 14_000_000, "food_looted": 14_000}]}
    return {**war, **extra}


class FakeClient:
    def __init__(self, nations, wars):
        self.nations, self.wars = nations, wars

    def query(self, name, variables=None):
        if name == "prices":
            return {"tradeprices": {"data": [{"food": 100}]}}
        if name == "beige":
            return {"nations": {"paginatorInfo": {"hasMorePages": False}, "data": self.nations}}
        return {"nations": {"data": self.wars}}


class DnrTests(unittest.TestCase):
    def test_shared_cases(self):
        cases = json.loads((ROOT / "shared" / "dnr_cases.json").read_text())
        dnr = DnrList.parse(cases["text"])
        for key, expected in (("blocked", True), ("allowed", False)):
            for c in cases[key]:
                self.assertEqual(dnr.blocks(c["nation_id"], c["nation"], c["alliance_id"], c["alliance"]), expected, c)


class ScanTests(unittest.TestCase):
    def test_loot_is_normalised(self):
        value = last_loot({"id": "7", "recent": [defeat()]}, PRICES)
        self.assertAlmostEqual(value, (14_000_000 + 1_400_000) / 1.4)

    def test_estimate_after_one_defeat(self):
        nation_row = {"id": "7", "recent": [defeat()]}
        self.assertAlmostEqual(estimate_loot(nation_row, PRICES, NOW), last_loot(nation_row, PRICES) * 0.9)

    def test_wins_and_peace_are_not_defeats(self):
        won = defeat(winner_id="7")
        peace = defeat(winner_id="0", attacks=[])
        self.assertIsNone(last_loot({"id": "7", "recent": [won, peace]}, PRICES))

    def test_filters(self):
        f, none = Filters(), DnrList()
        self.assertTrue(eligible(nation(), f, none, NOW))
        self.assertFalse(eligible(nation(beige_turns=0), f, none, NOW))
        self.assertFalse(eligible(nation(beige_turns=2), f, none, NOW))
        member = nation(alliance_id="5", alliance_position="MEMBER", alliance={"name": "A", "rank": 99})
        self.assertFalse(eligible(member, f, none, NOW))
        self.assertTrue(eligible(member, Filters(only_unaligned=False), none, NOW))
        top = {**member, "alliance": {"name": "A", "rank": 3}}
        self.assertFalse(eligible(top, Filters(only_unaligned=False), none, NOW))
        self.assertFalse(eligible(nation(), f, DnrList.parse("nation:7"), NOW))

    def test_scan(self):
        wars = [{"id": "7", "recent": [defeat()], "active": []}]
        [t] = scan(FakeClient([nation()], wars), Filters(min_loot=1), DnrList(), NOW)
        self.assertEqual(t.exit_unix, NOW + 3600)

    def test_full_slots_are_skipped(self):
        wars = [{"id": "7", "recent": [defeat()], "active": [{"def_id": "7", "turns_left": 5}] * 3}]
        self.assertEqual(scan(FakeClient([nation()], wars), Filters(min_loot=1), DnrList(), NOW), [])


class OutputTests(unittest.TestCase):
    def test_money_and_names(self):
        self.assertEqual(money(12_340_000), "$12.3M")
        self.assertEqual(money(None), "unknown")
        self.assertEqual(clean("@everyone [x](y)"), "everyone xy")

    def test_messages_fit_discord(self):
        targets = [Target(i, "N" * 40, "A" * 40, 1000, NOW + 3600, 1e7, 3, leader="L" * 40, alliance_id=5,
                          acronym="AC", odds=(1.0, 0.5, 0.0)) for i in range(40)]
        messages = build_messages(targets, limit=40)
        self.assertEqual(sum(len(m["embeds"]) for m in messages), 40)
        for m in messages:
            self.assertLessEqual(len(m["embeds"]), 10)
            self.assertLessEqual(sum(embed_size(e) for e in m["embeds"]), 6000)
            self.assertEqual(m["allowed_mentions"], {"parse": []})
        self.assertEqual(build_messages([]), [])

    def test_card(self):
        plain = embed(Target(7, "@everyone [x](y)", "No alliance", 1000, NOW, None, 3, flag="http://x/y.png"))
        self.assertEqual(plain["title"], "📡 everyone xy")
        self.assertNotIn("thumbnail", plain)  # only https images
        self.assertNotIn("alliance/id", plain["description"])
        rich = embed(Target(7, "n", "A", 1, NOW, 3e7, 1, alliance_id=5, flag="https://x/f.png",
                            alliance_flag="https://x/a.png"))
        self.assertEqual(rich["thumbnail"]["url"], "https://x/f.png")
        self.assertEqual(rich["author"]["icon_url"], "https://x/a.png")


class OddsTests(unittest.TestCase):
    def test_scan_adds_odds_and_skips_own_alliance(self):
        wars = [{"id": "7", "recent": [defeat()], "active": []}]
        me = {"alliance_id": "3", "soldiers": 1000, "tanks": 0, "aircraft": 10, "ships": 0}
        [t] = scan(FakeClient([nation()], wars), Filters(min_loot=1), DnrList(), NOW, me=me)
        self.assertEqual(t.odds, (1.0, 1.0, 0.0))
        mine = nation(alliance_id="3", alliance_position="APPLICANT")
        self.assertEqual(scan(FakeClient([mine], wars), Filters(min_loot=1), DnrList(), NOW, me=me), [])


class DefenceTests(unittest.TestCase):
    def test_only_new_incoming_wars(self):
        def war(defender, date):
            return {"att_id": "9", "def_id": defender, "date": date, "attacker": {"nation_name": "@x", "tanks": 1200}}

        mine = {"id": "1", "wars": [war("1", "2026-12-26T04:00:00+00:00"), war("2", "2026-12-26T04:00:00+00:00"),
                                    war("1", "2026-12-25T04:00:00+00:00")]}
        message = new_attacks(mine, NOW)
        text = message["embeds"][0]["description"]
        self.assertEqual(text.count("declared"), 1)
        self.assertIn("1,200", text)
        self.assertNotIn("@", text)
        self.assertIsNone(new_attacks({"id": "1", "wars": []}, NOW))


class ApiTests(unittest.TestCase):
    def test_retries_rate_limit_and_hides_key(self):
        calls = []

        def opener(request, timeout):
            calls.append(request)
            if len(calls) == 1:
                raise urllib.error.HTTPError(request.full_url, 429, "slow", {"Retry-After": "1"}, None)
            return io.BytesIO(b'{"errors":[{"message":"bad key SECRET"}]}')

        with self.assertRaises(ApiError) as caught:
            Client("SECRET", opener, lambda _: None).query("prices")
        self.assertNotIn("SECRET", str(caught.exception))
        self.assertEqual(len(calls), 2)

    def test_queries_exist(self):
        for name in ("me", "prices", "treaties", "beige", "wars", "live", "profile", "mine", "defence", "open", "find_id", "find_name", "find_leader"):
            text = (QUERIES / f"{name}.graphql").read_text()
            self.assertEqual(text.count("{"), text.count("}"), name)


if __name__ == "__main__":
    unittest.main()
