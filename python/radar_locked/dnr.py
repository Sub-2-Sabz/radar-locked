"""Do-not-raid list. One entry per line: `alliance:<id or name>`,
`nation:<id or name>`, or a bare nation id. `#` starts a comment."""
from __future__ import annotations

from dataclasses import dataclass, field


@dataclass
class DnrList:
    nations: set[str] = field(default_factory=set)
    alliances: set[str] = field(default_factory=set)

    @classmethod
    def parse(cls, text: str) -> "DnrList":
        out = cls()
        for raw in text.splitlines():
            line = raw.split("#", 1)[0].strip()
            if not line:
                continue
            kind, sep, value = line.partition(":")
            if not sep:
                kind, value = "nation", line
                if not value.isdigit():
                    continue
            kind, value = kind.strip().lower(), value.strip().lower()
            if not value:
                continue
            if kind == "nation":
                out.nations.add(value)
            elif kind == "alliance":
                out.alliances.add(value)
        return out

    def blocks(self, nation_id: int, nation: str, alliance_id: int, alliance: str) -> bool:
        if str(nation_id) in self.nations or (nation and nation.lower() in self.nations):
            return True
        if not alliance_id:
            return False
        return str(alliance_id) in self.alliances or bool(alliance and alliance.lower() in self.alliances)
