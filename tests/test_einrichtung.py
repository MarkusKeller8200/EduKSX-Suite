"""Einrichtung der VM-Vorlage (vm/einrichtung.py) mit einem nachgestellten Installer durchspielen."""
import json
import re
import ssl
import subprocess
import sys
import tempfile
import time
import unittest
import urllib.error
import urllib.request
from pathlib import Path

WURZEL = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(WURZEL / "vm"))
import einrichtung  # noqa: E402

GUT = {"domain": "suite.example", "email": "it@schule.example", "module": ["glossary"], "tls": "intern", "datenbank": "postgres",
       "sicherung": "", "passwort": "nur-fuer-die-probe"}
# Scheitert beim ersten Mal wie bei einem unerreichbaren Ziel der Sicherung, nachdem der Schlüssel schon angelegt ist
INSTALLER = """set -eu
ordner="$2"; antworten="$4"
mkdir -p "$ordner/secrets"
sed -n 's/^EDUKSX_SICHERUNG_SCHLUESSEL=//p' "$antworten" > "$ordner/secrets/restic_password"
[ -s "$ordner/secrets/restic_password" ] || echo neu-erzeugt > "$ordner/secrets/restic_password"
cp "$antworten" "$ordner/.env"
cat > "$ordner/eduksx" <<'X'
d="$(dirname "$0")"
case "$1" in
    admin) echo "Einmalpasswort  geheim-$2" > "$d/einmalpasswort-$2.txt"; echo "Konto angelegt" ;;
    blatt) echo "Schlüssel $(cat "$d/secrets/restic_password")" ;;
esac
X
echo "Images laden"
if [ ! -e "$0.zweimal" ]; then touch "$0.zweimal"; echo "✗ Ziel nicht erreichbar" >&2; exit 1; fi
"""


class Pruefen(unittest.TestCase):
    def felder(self, **anders):
        return set(einrichtung.pruefen(GUT | anders, ["glossary", "registry"]))

    def test_gute_angaben(self):
        self.assertEqual(self.felder(), set())

    def test_keine_zweite_zeile_in_der_antwortdatei(self):
        self.assertEqual(self.felder(email="a@b.ch\nEDUKSX_SIGNATUR=x"), {"email"})
        self.assertEqual(self.felder(domain="suite.example\n"), {"domain"})
        self.assertEqual(self.felder(passwort="nur-fuer-die\nroot:probe"), {"passwort"})
        self.assertEqual(self.felder(sicherung="s3:https://x.example/a", s3_kennung="a\nb", s3_schluessel="c"), {"s3_kennung"})

    def test_fehlende_angaben(self):
        self.assertEqual(self.felder(module=["fremd"], tls="lokal"), {"module", "tls"})
        self.assertEqual(self.felder(tls="eigen"), {"zertifikat", "zertifikat_schluessel"})
        self.assertEqual(self.felder(sicherung="s3:https://x.example/a"), {"s3_kennung", "s3_schluessel"})


class Ablauf(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.ort = Path(self.tmp.name)
        vorlage = self.ort / "vorlage"
        vorlage.mkdir()
        (vorlage / "module.liste").write_text("glossary|EduKSX-Glossary|Begriffe|app_key\n", encoding="utf-8")
        (vorlage / "VERSION").write_text("2026.11.0\n", encoding="utf-8")
        (vorlage / "install.sh").write_text(INSTALLER, encoding="utf-8")
        (self.ort / "statisch/einrichtung").mkdir(parents=True)
        (self.ort / "statisch/einrichtung/index.html").write_text("Einrichtung", encoding="utf-8")
        self.keks = ""
        self.starten()

    def starten(self):
        self.prozess = subprocess.Popen(
            [sys.executable, str(WURZEL / "vm/einrichtung.py"), "--probe", "--port", "18443", "--ordner", str(self.ort / "suite"),
             "--vorlage", str(self.ort / "vorlage"), "--ablage", str(self.ort / "ablage"), "--statisch", str(self.ort / "statisch")],
            stdout=subprocess.PIPE, text=True)
        self.addCleanup(self.prozess.stdout.close)
        self.addCleanup(self.prozess.wait)
        self.addCleanup(self.prozess.kill)
        self.code = self.naechster_code()

    def naechster_code(self):
        while True:
            zeile = self.prozess.stdout.readline()
            self.assertTrue(zeile, "Einrichtung beendet")
            if treffer := re.search(r"Einrichtungscode\s+(\S+)", zeile):
                return treffer[1]

    def rufen(self, pfad, daten=None, typ="application/json"):
        kopf = {"Content-Type": typ, "Cookie": self.keks}
        a = urllib.request.Request(f"https://127.0.0.1:18443{pfad}", None if daten is None else json.dumps(daten).encode(), kopf)
        try:
            with urllib.request.urlopen(a, context=ssl._create_unverified_context()) as r:
                self.keks = (r.headers.get("Set-Cookie") or self.keks).split(";")[0]
                return r.status, r.read().decode()
        except urllib.error.HTTPError as e:
            with e:
                return e.code, e.read().decode()

    def warten(self, zustand):
        for _ in range(100):
            stand = json.loads(self.rufen("/api/stand")[1])
            if stand["zustand"] == zustand:
                return stand
            time.sleep(0.1)
        self.fail(f"Zustand «{zustand}» nicht erreicht: {stand}")

    def test_von_der_anmeldung_bis_zum_ausschalten(self):
        self.assertEqual(self.rufen("/"), (200, "Einrichtung"))
        self.assertEqual(self.rufen("/../ablage/server.key")[0], 404)
        self.assertEqual(self.rufen("/api/stand")[0], 401)
        self.assertEqual(self.rufen("/api/einrichten", GUT)[0], 401)
        self.assertEqual(self.rufen("/api/anmelden", {"code": self.code}, "text/plain")[0], 400)
        self.assertEqual(self.rufen("/api/anmelden", {"code": self.code.lower()})[0], 200)

        self.assertEqual(self.rufen("/api/einrichten", GUT | {"domain": "Suite"})[0], 422)
        self.assertEqual(self.rufen("/api/einrichten", GUT)[0], 202)
        stand = self.warten("offen")
        self.assertEqual(stand["fehler"], "✗ Ziel nicht erreichbar")
        self.assertFalse((self.ort / "ablage/antworten").exists(), "Antwortdatei bleibt liegen")

        # Zweiter Versuch mit dem Schlüssel des ersten
        self.assertEqual(self.rufen("/api/einrichten", GUT)[0], 202)
        stand = self.warten("blatt")
        self.assertIn("Schlüssel neu-erzeugt", stand["blatt"])
        self.assertIn("geheim-glossary", stand["blatt"])
        self.assertNotIn("neu-erzeugt", "".join(stand["protokoll"]))
        self.assertIn("EDUKSX_DATENBANK=postgres\n", (self.ort / "suite/.env").read_text(encoding="utf-8"))

        # Neustart vor der Bestätigung: neuer Code, gleiches Blatt
        self.prozess.kill()
        self.prozess.wait()
        self.starten()
        self.assertEqual(self.rufen("/api/stand")[0], 401)
        self.rufen("/api/anmelden", {"code": self.code})
        self.assertIn("geheim-glossary", self.warten("blatt")["blatt"])

        self.assertEqual(self.rufen("/api/bestaetigen", {})[0], 200)
        self.assertEqual(self.prozess.wait(20), 0)
        self.assertFalse((self.ort / "suite/einmalpasswort-glossary.txt").exists())
        self.assertTrue((self.ort / "ablage/fertig").exists())

    def test_neuer_code_nach_fuenf_fehlversuchen(self):
        for _ in range(einrichtung.VERSUCHE):
            self.assertEqual(self.rufen("/api/anmelden", {"code": "falsch"})[0], 403)
        alt = self.code
        self.assertEqual(self.rufen("/api/anmelden", {"code": alt})[0], 403)
        self.code = self.naechster_code()
        self.assertNotEqual(alt, self.code)
        self.assertEqual(self.rufen("/api/anmelden", {"code": self.code})[0], 200)


if __name__ == "__main__":
    unittest.main()
