"""Minimal Politics & War GraphQL client (standard library only)."""
from __future__ import annotations

import json
import time
import urllib.error
import urllib.parse
import urllib.request
from pathlib import Path

URL = "https://api.politicsandwar.com/graphql"
QUERIES = Path(__file__).resolve().parents[2] / "app" / "assets" / "queries"


class ApiError(RuntimeError):
    """Never carries the API key, so it is safe to print in public CI logs."""


class Client:
    def __init__(self, key: str, opener=urllib.request.urlopen, sleep=time.sleep):
        self._key, self._open, self._sleep = key, opener, sleep

    def query(self, name: str, variables: dict | None = None) -> dict:
        body = json.dumps({
            "query": (QUERIES / f"{name}.graphql").read_text(encoding="utf-8"),
            "variables": variables or {},
        }).encode()
        request = urllib.request.Request(
            f"{URL}?api_key={urllib.parse.quote(self._key)}",
            data=body,
            headers={"Content-Type": "application/json", "User-Agent": "radar-locked"},
        )
        for attempt in range(4):
            try:
                with self._open(request, timeout=30) as response:
                    payload = json.load(response)
                break
            except urllib.error.HTTPError as error:
                if error.code != 429 and error.code < 500:
                    raise ApiError(f"P&W API returned HTTP {error.code}") from None
                wait = error.headers.get("Retry-After") if error.headers else None
                self._sleep(min(float(wait or 2 ** attempt * 2), 60))
            except (urllib.error.URLError, TimeoutError, ValueError):
                self._sleep(2 ** attempt)
        else:
            raise ApiError("P&W API did not answer after 4 tries")
        if payload.get("errors"):
            message = str(payload["errors"][0].get("message", "unknown error"))
            raise ApiError(message.replace(self._key, "***"))
        return payload.get("data") or {}
