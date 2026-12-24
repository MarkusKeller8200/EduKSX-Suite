#!/usr/bin/env python3
"""Einrichtung der VM-Vorlage beim ersten Start: fragt im Browser, was sonst install.sh in der Konsole fragt.

    python3 einrichtung.py                       auf der VM (Dienst eduksx-einrichtung)
    python3 einrichtung.py --probe …             ohne Eingriff ins System (nur für tests/test_einrichtung.py)

Die Konsole der VM zeigt Adresse, Einrichtungscode und Fingerabdruck des Zertifikats. Nur wer die Konsole sieht, kann die
Einrichtung bedienen. Am Schluss erscheinen Wiederherstellungsblatt und Einmalpasswörter ein einziges Mal; nach der
Bestätigung schaltet sich der Dienst für immer aus. Nur Python-Standardbibliothek.
"""
from __future__ import annotations

import argparse
import hmac
import http.server
import json
import re
import secrets
import shutil
import socket
import ssl
import subprocess
import threading
import time
from http.cookies import SimpleCookie
from pathlib import Path

ZEICHEN = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789"  # ohne 0/O und 1/I, die auf der Konsole gleich aussehen
VERSUCHE = 5
TYPEN = {".html": "text/html; charset=utf-8", ".js": "text/javascript", ".css": "text/css", ".svg": "image/svg+xml", ".woff2": "font/woff2"}
KOPFZEILEN = {
    "Content-Security-Policy": "default-src 'self'; style-src 'self' 'unsafe-inline'; frame-ancestors 'none'; form-action 'self'; base-uri 'none'",
    "X-Content-Type-Options": "nosniff",
    "Referrer-Policy": "no-referrer",
    "Cache-Control": "no-store",
}
# Feld → (Muster, Hinweis); dieselben Muster wie in paket/install.sh, das nochmals prüft
FELDER = {
    "domain": (r"[a-z0-9]([a-z0-9-]*[a-z0-9])?(\.[a-z0-9]([a-z0-9-]*[a-z0-9])?)+", "Adresse ohne https:// und in Kleinbuchstaben, zum Beispiel eduksx.schule.ch"),
    "email": (r"[^ @,]+@[^ @,]+\.[^ @,]+", "Gültige E-Mail-Adresse, zum Beispiel informatik@schule.ch"),
    "tls": (r"auto|intern|eigen|proxy", "Bitte eine Art wählen"),
    "datenbank": (r"sqlite|postgres", "Bitte eine Datenbank wählen"),
    "sicherung": (r"|s3:https://[^ ]+", "Adresse, die mit s3:https:// beginnt"),
    "passwort": (r".{12,128}", "Mindestens 12 Zeichen"),
}


def pruefen(angaben: dict, module: list[str]) -> dict[str, str]:
    """Fehler je Feld. Zeilenumbrüche sind überall verboten: Die Antwortdatei hat eine Angabe je Zeile."""
    fehler = {f: hinweis for f, (muster, hinweis) in FELDER.items()
              if not re.fullmatch(muster, str(angaben.get(f, ""))) or not str(angaben.get(f, "")).isprintable()}
    gewaehlt = angaben.get("module")
    if not isinstance(gewaehlt, list) or not gewaehlt or not set(map(str, gewaehlt)) <= set(module):
        fehler["module"] = "Mindestens ein Modul wählen"
    if angaben.get("sicherung"):
        for f in ("s3_kennung", "s3_schluessel"):
            if not re.fullmatch(r"[!-~]{1,256}", str(angaben.get(f, ""))):
                fehler[f] = "Für ein Ziel im Internet nötig"
    if angaben.get("tls") == "eigen":
        for f, art in (("zertifikat", "CERTIFICATE"), ("zertifikat_schluessel", "PRIVATE KEY")):
            if f"{art}-----" not in str(angaben.get(f, "")):
                fehler[f] = "Datei im Format PEM wählen"
    return fehler


def antworten(angaben: dict, ordner: Path, ablage: Path, schluessel: str) -> str:
    """Antwortdatei für install.sh."""
    zeilen = {
        "EDUKSX_DOMAIN": angaben["domain"],
        "EDUKSX_ADMIN_EMAIL": angaben["email"],
        "EDUKSX_MODULE": ",".join(angaben["module"]),
        "EDUKSX_TLS": angaben["tls"],
        "EDUKSX_DATENBANK": angaben["datenbank"],
        "EDUKSX_SICHERUNG": angaben["sicherung"] or f"{ordner}/sicherung",
    }
    if angaben["sicherung"]:
        zeilen |= {"AWS_ACCESS_KEY_ID": angaben["s3_kennung"], "AWS_SECRET_ACCESS_KEY": angaben["s3_schluessel"]}
    if angaben["tls"] == "eigen":
        zeilen |= {"EDUKSX_ZERTIFIKAT": f"{ablage}/zertifikat.pem", "EDUKSX_ZERTIFIKAT_SCHLUESSEL": f"{ablage}/schluessel.pem"}
    if schluessel:
        zeilen["EDUKSX_SICHERUNG_SCHLUESSEL"] = schluessel
    return "".join(f"{k}={v}\n" for k, v in zeilen.items())


def geheim_schreiben(datei: Path, inhalt: str) -> None:
    datei.unlink(missing_ok=True)
    datei.touch(mode=0o600)
    datei.write_text(inhalt, encoding="utf-8")


class Einrichtung:
    """Zustand der Einrichtung: offen → laeuft → blatt → fertig, bei einem Fehler zurück zu den Angaben."""

    def __init__(self, ordner: Path, vorlage: Path, ablage: Path, probe: bool) -> None:
        self.ordner, self.vorlage, self.ablage, self.probe = ordner, vorlage, ablage, probe
        self.sperre = threading.Lock()
        self.fertig = threading.Event()
        self.zustand, self.fehler, self.blatt = "offen", "", ""
        self.protokoll: list[str] = []
        self.module = [dict(zip(("schluessel", "name", "untertitel"), z.split("|")))
                       for z in (vorlage / "module.liste").read_text(encoding="utf-8").splitlines()]
        self.sitzung = ""
        self.neuer_code()
        if (ablage / "installiert").exists():  # Neustart vor der Bestätigung: Blatt nochmals zeigen
            self.zustand = "laeuft"
            threading.Thread(target=self.abschliessen, daemon=True).start()

    def neuer_code(self) -> None:
        self.code, self.falsch = "".join(secrets.choice(ZEICHEN) for _ in range(8)), 0

    def anmelden(self, code: str) -> str | None:
        with self.sperre:
            if hmac.compare_digest(re.sub(r"[^A-Z0-9]", "", code.upper()).encode(), self.code.encode()):
                self.falsch = 0
                self.sitzung = self.sitzung or secrets.token_urlsafe(32)
                return self.sitzung
            self.falsch += 1
            if self.falsch >= VERSUCHE:
                self.neuer_code()
            return None

    def stand(self) -> dict:
        return {"zustand": self.zustand, "fehler": self.fehler, "protokoll": self.protokoll[-200:], "blatt": self.blatt,
                "version": (self.vorlage / "VERSION").read_text(encoding="utf-8").strip(), "module": self.module}

    def starten(self, angaben: dict) -> dict[str, str]:
        fehler = pruefen(angaben, [m["schluessel"] for m in self.module])
        if fehler:
            return fehler
        with self.sperre:
            if self.zustand != "offen":
                return {"allgemein": "Die Einrichtung läuft schon."}
            self.zustand, self.fehler, self.protokoll = "laeuft", "", []
        threading.Thread(target=self.installieren, args=(angaben,), daemon=True).start()
        return {}

    def befehl(self, *teile: str, still: bool = False) -> str:
        """Ausführen, Ausgabe laufend ins Protokoll (ausser bei Zugangsdaten), bei einem Fehler abbrechen."""
        ausgabe = []
        with subprocess.Popen(["sh", *teile], stdin=subprocess.DEVNULL, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                              encoding="utf-8", errors="replace") as p:
            for zeile in p.stdout:
                zeile = re.sub(r"\x1b\[[0-9;?]*[A-Za-z]", "", zeile.rstrip())
                ausgabe.append(zeile)
                if zeile and not still:
                    self.protokoll.append(zeile)
        if p.returncode:
            raise RuntimeError(next((z for z in reversed(ausgabe) if z.startswith("✗")), "Die Einrichtung ist fehlgeschlagen."))
        return "\n".join(ausgabe)

    def installieren(self, angaben: dict) -> None:
        try:
            schluessel = self.verwerfen()
            (self.ablage / "begonnen").touch()
            if angaben["tls"] == "eigen":
                geheim_schreiben(self.ablage / "zertifikat.pem", angaben["zertifikat"])
                geheim_schreiben(self.ablage / "schluessel.pem", angaben["zertifikat_schluessel"])
            datei = self.ablage / "antworten"
            geheim_schreiben(datei, antworten(angaben, self.ordner, self.ablage, schluessel))
            if not self.probe:
                subprocess.run(["chpasswd"], input=f"eduksx:{angaben['passwort']}\n", text=True, check=True, capture_output=True)
            self.befehl(str(self.vorlage / "install.sh"), "--ordner", str(self.ordner), "--antworten", str(datei))
            (self.ablage / "installiert").touch()
        except (OSError, RuntimeError, subprocess.SubprocessError) as e:
            self.fehler = str(e) if isinstance(e, RuntimeError) else "Die Einrichtung ist fehlgeschlagen. Näheres im Protokoll des Servers."
            print(f"Einrichtung: {type(e).__name__}", flush=True)
            self.zustand = "offen"
            return
        finally:
            for name in ("antworten", "zertifikat.pem", "schluessel.pem"):
                (self.ablage / name).unlink(missing_ok=True)
        self.abschliessen()

    def verwerfen(self) -> str:
        """Reste eines gescheiterten Versuchs entfernen. Den Schlüssel der Sicherung behalten, weil am Ziel schon eine
        damit verschlüsselte Ablage liegen kann. Daten gibt es vor der Bestätigung noch keine."""
        if not (self.ablage / "begonnen").exists() or not self.ordner.exists():
            return ""
        datei = self.ordner / "secrets/restic_password"
        schluessel = datei.read_text(encoding="utf-8").strip() if datei.exists() else ""
        if (self.ordner / "eduksx").exists():
            subprocess.run(["sh", str(self.ordner / "eduksx"), "stop"], stdin=subprocess.DEVNULL, capture_output=True, check=False)
        shutil.rmtree(self.ordner)
        return schluessel

    def abschliessen(self) -> None:
        """Erstes Konto je Modul anlegen, danach Blatt und Einmalpasswörter zeigen (nur im Arbeitsspeicher)."""
        eduksx = str(self.ordner / "eduksx")
        teile = []
        try:
            einstellungen = (self.ordner / ".env").read_text(encoding="utf-8")
            for m in re.search(r"^EDUKSX_MODULE=(.*)$", einstellungen, re.M)[1].split(","):
                datei = self.ordner / f"einmalpasswort-{m}.txt"
                if not datei.exists():
                    self.befehl(eduksx, "admin", m)
                teile.append(datei.read_text(encoding="utf-8"))
        except (OSError, RuntimeError) as e:
            teile.append(f"Nicht alle Konten sind angelegt ({e}). Auf dem Server nachholen: sudo eduksx admin <modul>\n")
        try:
            self.blatt = self.befehl(eduksx, "blatt", still=True) + "\n\nERSTE ANMELDUNG\n\n" + "\n".join(teile)
            self.zustand = "blatt"
        except (OSError, RuntimeError):
            self.fehler = "Das Wiederherstellungsblatt lässt sich nicht anzeigen. Den Server neu starten."

    def bestaetigen(self) -> bool:
        with self.sperre:
            if self.zustand != "blatt":
                return False
            self.zustand, self.blatt = "fertig", ""
        for datei in self.ordner.glob("einmalpasswort-*.txt"):
            datei.unlink()
        (self.ablage / "fertig").touch()
        self.fertig.set()
        return True


class Anfrage(http.server.BaseHTTPRequestHandler):
    einrichtung: Einrichtung
    statisch: Path
    timeout = 30
    server_version, sys_version = "EduKSX", ""

    def log_message(self, *_: object) -> None:
        """Keine Zugriffe protokollieren."""

    def senden(self, status: int, inhalt: bytes, typ: str, **kopf: str) -> None:
        self.send_response(status)
        for k, v in (KOPFZEILEN | {"Content-Type": typ, "Content-Length": str(len(inhalt))} | kopf).items():
            self.send_header(k, v)
        self.end_headers()
        if self.command != "HEAD":
            self.wfile.write(inhalt)

    def json(self, status: int, daten: dict, **kopf: str) -> None:
        self.senden(status, json.dumps(daten).encode(), "application/json", **kopf)

    def angemeldet(self) -> bool:
        keks = SimpleCookie(self.headers.get("Cookie", "")).get("einrichtung")
        soll = self.einrichtung.sitzung
        return bool(soll and keks and hmac.compare_digest(keks.value.encode(), soll.encode()))

    def do_GET(self) -> None:
        pfad = self.path.split("?")[0]
        if pfad == "/api/stand":
            self.json(200, self.einrichtung.stand()) if self.angemeldet() else self.json(401, {})
            return
        datei = (self.statisch / ("einrichtung/index.html" if pfad == "/" else pfad.lstrip("/"))).resolve()
        if datei.is_relative_to(self.statisch) and datei.is_file() and datei.suffix in TYPEN:
            self.senden(200, datei.read_bytes(), TYPEN[datei.suffix])
        else:
            self.json(404, {})

    do_HEAD = do_GET

    def do_POST(self) -> None:
        # Mit JSON als Typ schickt kein fremdes Formular etwas hierher; dazu kommt SameSite=Strict
        laenge = self.headers.get("Content-Length", "")
        if self.headers.get("Content-Type") != "application/json" or not laenge.isdigit() or int(laenge) > 200_000:
            self.json(400, {})
            return
        try:
            daten = json.loads(self.rfile.read(int(laenge)))
        except ValueError:
            daten = None
        if not isinstance(daten, dict):
            self.json(400, {})
            return
        if self.path == "/api/anmelden":
            sitzung = self.einrichtung.anmelden(str(daten.get("code", "")))
            if sitzung:
                self.json(200, {}, **{"Set-Cookie": f"einrichtung={sitzung}; Path=/; Secure; HttpOnly; SameSite=Strict"})
            else:
                time.sleep(1)
                self.json(403, {})
        elif not self.angemeldet():
            self.json(401, {})
        elif self.path == "/api/einrichten":
            fehler = self.einrichtung.starten(daten)
            self.json(422 if fehler else 202, {"fehler": fehler})
        elif self.path == "/api/bestaetigen":
            self.json(200 if self.einrichtung.bestaetigen() else 409, {})
        else:
            self.json(404, {})


class Server(http.server.ThreadingHTTPServer):
    daemon_threads = True

    def __init__(self, adresse: tuple[str, int], anfrage: type, kontext: ssl.SSLContext) -> None:
        self.kontext = kontext
        super().__init__(adresse, anfrage)

    def get_request(self) -> tuple[ssl.SSLSocket, object]:
        # Handshake erst im eigenen Thread: Wer nur verbindet und schweigt, hält niemanden auf
        s, adresse = self.socket.accept()
        s.settimeout(30)
        return self.kontext.wrap_socket(s, server_side=True, do_handshake_on_connect=False), adresse

    def handle_error(self, request: object, client_address: object) -> None:
        """Abgebrochene Verbindungen sind normal (Browser lehnen das Zertifikat zuerst ab)."""


def zertifikat(ablage: Path) -> tuple[ssl.SSLContext, str]:
    """Selbst signiertes Zertifikat dieser VM und sein Fingerabdruck (SHA-256)."""
    cert, key = ablage / "server.crt", ablage / "server.key"
    if not cert.exists():
        subprocess.run(["openssl", "req", "-x509", "-newkey", "ec", "-pkeyopt", "ec_paramgen_curve:prime256v1", "-nodes", "-days", "825",
                        "-subj", "/CN=EduKSX Einrichtung", "-keyout", str(key), "-out", str(cert)], check=True, capture_output=True)
        key.chmod(0o600)
    kontext = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
    kontext.load_cert_chain(cert, key)
    summe = subprocess.run(["openssl", "x509", "-in", str(cert), "-noout", "-fingerprint", "-sha256"], check=True, capture_output=True, text=True)
    return kontext, summe.stdout.strip().split("=")[1]


def eigene_adresse() -> str:
    """Adresse der VM im Schulnetz; es wird nichts gesendet."""
    with socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as s:
        try:
            s.connect(("192.0.2.1", 9))
            return s.getsockname()[0]
        except OSError:
            return ""


def anzeige(einrichtung: Einrichtung, port: int, abdruck: str) -> str:
    ip = eigene_adresse()
    code = f"{einrichtung.code[:4]}-{einrichtung.code[4:]}"
    adresse = f"https://{ip}:{port}" if ip else "(noch keine Adresse im Netz, bitte Netzwerk der VM prüfen)"
    return (f"\nEduKSX-Suite einrichten\n\n  Im Browser öffnen   {adresse}\n  Einrichtungscode    {code}\n\n"
            f"  Der Browser warnt vor dem Zertifikat. Fingerabdruck (SHA-256) vergleichen:\n"
            f"  {abdruck[:47]}\n  {abdruck[48:]}\n\n")


def konsole(text: str) -> None:
    """Text über der Anmeldung auf allen Konsolen zeigen."""
    Path("/etc/issue.d").mkdir(exist_ok=True)
    geheim_schreiben(Path("/etc/issue.d/eduksx.issue"), text.replace("\\", "\\\\"))
    subprocess.run(["agetty", "--reload"], check=False, capture_output=True)


def main() -> None:
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("--ordner", type=Path, default=Path("/opt/eduksx"))
    p.add_argument("--vorlage", type=Path, default=Path("/opt/eduksx-vorlage/eduksx-suite"))
    p.add_argument("--ablage", type=Path, default=Path("/var/lib/eduksx-einrichtung"))
    p.add_argument("--statisch", type=Path, default=Path("/opt/eduksx-vorlage/oberflaeche"))
    p.add_argument("--port", type=int, default=8443)
    p.add_argument("--probe", action="store_true")
    a = p.parse_args()

    a.ablage.mkdir(parents=True, exist_ok=True, mode=0o700)
    # Schon in der Konsole mit install.sh eingerichtet: nichts anfassen
    if (a.ordner / ".env").exists() and not (a.ablage / "begonnen").exists():
        (a.ablage / "fertig").touch()
        return
    kontext, abdruck = zertifikat(a.ablage)
    e = Einrichtung(a.ordner, a.vorlage, a.ablage, a.probe)
    Anfrage.einrichtung, Anfrage.statisch = e, a.statisch.resolve()
    server = Server(("127.0.0.1" if a.probe else "", a.port), Anfrage, kontext)
    threading.Thread(target=server.serve_forever, daemon=True).start()

    alt = ""
    while not e.fertig.is_set():
        neu = anzeige(e, a.port, abdruck)
        if neu != alt:
            print(neu, flush=True) if a.probe else konsole(neu)
            alt = neu
        e.fertig.wait(5)
    if not a.probe:
        domain = re.search(r"^EDUKSX_DOMAIN=(.*)$", (a.ordner / ".env").read_text(encoding="utf-8"), re.M)[1]
        konsole(f"\nEduKSX-Suite: https://{domain}\nAnmeldung auf dem Server: Benutzer eduksx\n\n")
    time.sleep(3)  # die letzte Antwort noch ausliefern
    server.shutdown()


if __name__ == "__main__":
    main()
