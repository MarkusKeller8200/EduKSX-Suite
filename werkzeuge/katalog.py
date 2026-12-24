"""Modulkatalog (suite.toml) und Sperrdatei (suite.lock.json) lesen und gegeneinander prüfen."""
from __future__ import annotations

import json
import re
import tomllib
from pathlib import Path

WURZEL = Path(__file__).resolve().parent.parent
KATALOG = WURZEL / "suite.toml"
SPERRE = WURZEL / "suite.lock.json"

SCHLUESSEL = re.compile(r"[a-z][a-z0-9]{1,15}")  # Modulschlüssel nach dem Modulregister (API-Standard G2)
DIGEST = re.compile(r"sha256:[0-9a-f]{64}")


class KatalogFehler(Exception):
    pass


def katalog(datei: Path = KATALOG) -> dict:
    k = tomllib.loads(datei.read_text(encoding="utf-8"))
    gesehen = set()
    for e in eintraege(k):
        s = e["schluessel"]
        if not SCHLUESSEL.fullmatch(s):
            raise KatalogFehler(f"Schlüssel «{s}» ist ungültig")
        if s in gesehen:
            raise KatalogFehler(f"Schlüssel «{s}» kommt doppelt vor")
        gesehen.add(s)
    return k


def eintraege(k: dict) -> list[dict]:
    """Module und Dienste: alles, was ein Image hat."""
    return [*k.get("modul", []), *k.get("dienst", [])]


def sperre(datei: Path = SPERRE) -> dict[str, dict]:
    return json.loads(datei.read_text(encoding="utf-8"))["images"]


def abgleichen(k: dict, s: dict[str, dict]) -> None:
    """Katalog und Sperrdatei müssen zusammenpassen, sonst wird nicht gebaut."""
    soll = {e["schluessel"]: e for e in eintraege(k)}
    if set(soll) != set(s):
        raise KatalogFehler(f"suite.lock.json passt nicht zum Katalog: {sorted(set(soll) ^ set(s))} – sperren.py ausführen")
    for name, e in soll.items():
        if (s[name]["image"], s[name]["tag"]) != (e["image"], e["tag"]):
            raise KatalogFehler(f"{name}: Image oder Tag geändert – sperren.py ausführen")
        if not DIGEST.fullmatch(s[name]["digest"]):
            raise KatalogFehler(f"{name}: kein gültiger Digest")
