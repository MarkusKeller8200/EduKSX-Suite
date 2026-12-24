#!/usr/bin/env python3
"""Digests der Images aus den Registrys holen und in suite.lock.json festlegen.

    python3 werkzeuge/sperren.py                 Digest zu jedem Tag im Katalog holen und schreiben
    python3 werkzeuge/sperren.py --signaturen    Signaturen aller Module prüfen (braucht Docker, cosign läuft im Container)

Nur Python-Standardbibliothek. Gebaut wird danach immer mit dem Digest, nie mit dem Tag.
"""
from __future__ import annotations

import argparse
import json
import subprocess
import sys
import urllib.request

import katalog

AUSSTELLER = "https://token.actions.githubusercontent.com"
FORMATE = ", ".join([
    "application/vnd.oci.image.index.v1+json",
    "application/vnd.docker.distribution.manifest.list.v2+json",
    "application/vnd.oci.image.manifest.v1+json",
    "application/vnd.docker.distribution.manifest.v2+json",
])


def _token(registry: str, name: str) -> str:
    url = {
        "ghcr.io": f"https://ghcr.io/token?scope=repository:{name}:pull",
        "docker.io": f"https://auth.docker.io/token?service=registry.docker.io&scope=repository:{name}:pull",
    }[registry]
    with urllib.request.urlopen(url, timeout=30) as antwort:
        return json.load(antwort)["token"]


def digest(image: str, tag: str) -> str:
    registry, name = image.split("/", 1)
    server = "registry-1.docker.io" if registry == "docker.io" else registry
    anfrage = urllib.request.Request(
        f"https://{server}/v2/{name}/manifests/{tag}", method="HEAD",
        headers={"Authorization": f"Bearer {_token(registry, name)}", "Accept": FORMATE})
    with urllib.request.urlopen(anfrage, timeout=30) as antwort:
        return antwort.headers["Docker-Content-Digest"]


def sperren() -> None:
    alt = katalog.sperre() if katalog.SPERRE.exists() else {}
    neu = {}
    for e in katalog.eintraege(katalog.katalog()):
        s = e["schluessel"]
        neu[s] = {"image": e["image"], "tag": e["tag"], "digest": digest(e["image"], e["tag"])}
        print(("=" if alt.get(s) == neu[s] else "→"), s, e["tag"], neu[s]["digest"])
    katalog.SPERRE.write_text(json.dumps({"format": 1, "images": neu}, indent=2) + "\n", encoding="utf-8")


def signaturen() -> int:
    """Jedes Modul-Image muss vom Workflow «image» des eigenen Repositorys signiert sein (cosign, GitHub OIDC)."""
    k, s = katalog.katalog(), katalog.sperre()
    katalog.abgleichen(k, s)
    cosign = f"{s['cosign']['image']}@{s['cosign']['digest']}"
    fehler = 0
    for m in k["modul"]:
        image = f"{m['image']}@{s[m['schluessel']]['digest']}"
        r = subprocess.run(
            ["docker", "run", "--rm", cosign, "verify", image, "--certificate-oidc-issuer", AUSSTELLER, "--certificate-identity-regexp",
             rf"^https://github\.com/{m['repo']}/\.github/workflows/image\.yml@refs/(heads/main|tags/v.+)$"],
            capture_output=True, text=True)
        print("✓" if r.returncode == 0 else "✗", image)
        if r.returncode:
            print(r.stderr.strip(), file=sys.stderr)
            fehler = 1
    return fehler


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--signaturen", action="store_true", help="nur prüfen, nichts schreiben")
    if p.parse_args().signaturen:
        sys.exit(signaturen())
    sperren()
