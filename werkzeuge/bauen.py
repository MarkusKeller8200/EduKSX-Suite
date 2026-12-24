#!/usr/bin/env python3
"""Das Bundle bauen: ein Paket mit einer Version, darin alle Module mit Digest.

    python3 werkzeuge/bauen.py                   dist/eduksx-suite-<Version>.tar.gz und install.sh
    python3 werkzeuge/bauen.py --mit-images      dazu alle Images, für Server ohne Zugang zur Registry
    python3 werkzeuge/bauen.py --version X       andere Version (nur für Proben)
    python3 werkzeuge/bauen.py --ersatz modul=image   anderes Image für ein Modul (nur für Proben)

Gleicher Stand ergibt eine gleiche Datei (feste Zeitstempel und Rechte), ausser mit --mit-images.
Nur Python-Standardbibliothek; die Startseite muss vorher gebaut sein (oberflaeche/), --mit-images braucht Docker.
"""
from __future__ import annotations

import argparse
import gzip
import hashlib
import io
import json
import re
import shutil
import subprocess
import tarfile
import tempfile
from pathlib import Path

import katalog

ORDNER = "eduksx-suite"
VERSION = re.compile(r"\d{4}\.\d{1,2}\.\d+(-[a-z]+\.\d+)?")
# Nur diese Arten von Dateien gehören ins Paket; alles andere liegt versehentlich im Ordner
ENDUNGEN = {"", ".caddy", ".html", ".php", ".sh", ".yaml"}
AUSFUEHRBAR = {"install.sh", "eduksx"}


def stufe(version: str) -> str:
    """Stempel in der Oberfläche (EduKSX-UI GUIDELINE §4.1): erst eine Version mit Abschnitt im CHANGELOG ist stabil."""
    vorab = re.search(r"-([a-z]+)\.", version)
    if vorab:
        return vorab[1]
    return "stabil" if f"## [{version}]" in (katalog.WURZEL / "CHANGELOG.md").read_text(encoding="utf-8") else "dev"


def oberflaeche() -> Path:
    """Gebaute Startseite; fehlt sie oder ist sie älter als ihr Quelltext, wird nicht gebaut."""
    ordner = katalog.WURZEL / "oberflaeche"
    fertig = ordner / "dist/index.html"
    quellen = [*(ordner / "src").rglob("*"), *ordner.glob("*.*"), ordner / "system/index.html"]
    if not fertig.is_file() or fertig.stat().st_mtime < max(q.stat().st_mtime for q in quellen):
        raise katalog.KatalogFehler("Oberfläche fehlt oder ist veraltet: npm --prefix oberflaeche ci && npm --prefix oberflaeche run build")
    return ordner / "dist"


def suite_env(version: str, referenzen: dict[str, str]) -> str:
    zeilen = [f"# Erzeugt von werkzeuge/bauen.py – nicht ändern. Alle Images der EduKSX-Suite {version}.",
              f"SUITE_STUFE={stufe(version)}"]
    zeilen += [f"{s.upper()}_IMAGE={r}" for s, r in referenzen.items()]
    return "\n".join(zeilen) + "\n"


def module_liste(k: dict) -> str:
    """Eine Zeile je Modul für die Shell: schluessel|Name|Untertitel|Geheimnisse."""
    return "".join(f"{m['schluessel']}|{m['name']}|{m['untertitel']}|{' '.join(m['geheimnisse'])}\n" for m in k["modul"])


def installer(ziel: Path, version: str, cosign: str) -> None:
    """install.sh lädt allein geladen das Paket nach; dafür kennt es Version und Prüfwerkzeug mit Digest."""
    text = (katalog.WURZEL / "paket/install.sh").read_text(encoding="utf-8")
    ziel.write_text(text.replace("@VERSION@", version).replace("@COSIGN@", cosign), encoding="utf-8")


def zusammenstellen(ziel: Path, version: str, k: dict, referenzen: dict[str, str]) -> None:
    fremd = [str(p.relative_to(katalog.WURZEL)) for p in (katalog.WURZEL / "paket").rglob("*")
             if p.is_file() and (p.suffix not in ENDUNGEN or p.name.startswith("."))]
    if fremd:
        raise katalog.KatalogFehler(f"Gehört nicht ins Paket: {', '.join(fremd)}")
    shutil.copytree(katalog.WURZEL / "paket", ziel)
    shutil.copytree(oberflaeche(), ziel / "startseite", dirs_exist_ok=True)
    for datei in ("LICENSE", "docs/SELBST-HOSTEN.md"):
        shutil.copy(katalog.WURZEL / datei, ziel / Path(datei).name)
    (ziel / "VERSION").write_text(version + "\n", encoding="utf-8")
    (ziel / "suite.env").write_text(suite_env(version, referenzen), encoding="utf-8")
    (ziel / "module.liste").write_text(module_liste(k), encoding="utf-8")
    installer(ziel / "install.sh", version, referenzen["cosign"])
    fehlend = [m["schluessel"] for m in k["modul"]
               if not all((ziel / "module" / o / f"{m['schluessel']}.yaml").is_file() for o in ("", "postgres"))]
    if fehlend:
        raise katalog.KatalogFehler(f"Compose-Baustein fehlt: {', '.join(fehlend)}")


def packen(quelle: Path, ziel: Path) -> None:
    """tar.gz ohne Zeitstempel, Benutzer und Umgebung: gleiche Eingabe, gleiche Datei."""
    with ziel.open("wb") as roh, gzip.GzipFile(filename="", mode="wb", fileobj=roh, mtime=0) as gz, \
            tarfile.open(fileobj=gz, mode="w", format=tarfile.PAX_FORMAT) as tar:
        for pfad in [quelle, *sorted(quelle.rglob("*"))]:
            info = tar.gettarinfo(pfad, arcname=str(Path(ORDNER) / pfad.relative_to(quelle)))
            info.mtime, info.uid, info.gid, info.uname, info.gname, info.pax_headers = 0, 0, 0, "root", "root", {}
            info.mode = 0o755 if pfad.is_dir() or pfad.name in AUSFUEHRBAR else 0o644
            if pfad.is_file():
                with pfad.open("rb") as inhalt:
                    tar.addfile(info, inhalt)
            else:
                tar.addfile(info, io.BytesIO())


def images_beilegen(ziel: Path, version: str, referenzen: dict[str, str]) -> dict[str, str]:
    """Images nach images.tar speichern. «docker load» kennt keine Digests, darum erhalten sie lokale Namen;
    für ihre Unversehrtheit steht dann Prüfsumme und Signatur des ganzen Pakets."""
    lokal = {}
    for s, r in referenzen.items():
        if subprocess.run(["docker", "image", "inspect", r], capture_output=True).returncode:
            subprocess.run(["docker", "pull", "--quiet", r], check=True)
        lokal[s] = f"eduksx-suite/{s}:{version}"
        subprocess.run(["docker", "tag", r, lokal[s]], check=True)
    subprocess.run(["docker", "save", "--output", str(ziel / "images.tar"), *lokal.values()], check=True)
    return lokal


def bauen(version: str, ausgabe: Path, ersatz: dict[str, str] | None = None, mit_images: bool = False) -> Path:
    if not VERSION.fullmatch(version):
        raise katalog.KatalogFehler(f"Version «{version}» passt nicht zu JJJJ.MM.N")
    k, s = katalog.katalog(), katalog.sperre()
    katalog.abgleichen(k, s)
    referenzen = {name: f"{e['image']}@{e['digest']}" for name, e in s.items()}
    unbekannt = set(ersatz or {}) - set(referenzen)
    if unbekannt:
        raise katalog.KatalogFehler(f"--ersatz: unbekannt {', '.join(unbekannt)}")
    referenzen |= ersatz or {}
    ausgabe.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        ordner = Path(tmp) / ORDNER
        zusammenstellen(ordner, version, k, referenzen)
        name = f"eduksx-suite-{version}"
        if mit_images:
            lokal = images_beilegen(ordner, version, referenzen)
            (ordner / "suite.env").write_text(suite_env(version, lokal), encoding="utf-8")
            name += "-mit-images"
        paket = ausgabe / f"{name}.tar.gz"
        packen(ordner, paket)
    installer(ausgabe / "install.sh", version, f"{s['cosign']['image']}@{s['cosign']['digest']}")
    with paket.open("rb") as inhalt:
        summe = hashlib.file_digest(inhalt, "sha256").hexdigest()
    paket.with_name(paket.name + ".sha256").write_text(f"{summe}  {paket.name}\n", encoding="utf-8")
    return paket


if __name__ == "__main__":
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--version", default=(katalog.WURZEL / "VERSION").read_text(encoding="utf-8").strip())
    p.add_argument("--ausgabe", type=Path, default=katalog.WURZEL / "dist")
    p.add_argument("--ersatz", action="append", default=[], metavar="MODUL=IMAGE")
    p.add_argument("--mit-images", action="store_true")
    a = p.parse_args()
    try:
        datei = bauen(a.version, a.ausgabe, dict(e.split("=", 1) for e in a.ersatz), a.mit_images)
    except katalog.KatalogFehler as f:
        raise SystemExit(f"✗ {f}")
    print(f"✓ {datei} ({datei.stat().st_size / 1024:.0f} KB)\n  {datei.with_name(datei.name + '.sha256').read_text().strip()}")
