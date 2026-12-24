#!/usr/bin/env python3
"""Die fertige VM-Vorlage starten und einrichten wie eine Schule: Code von der Konsole lesen, im Browser-Weg einrichten,
an der Konsole anmelden, neu starten. Braucht KVM, qemu und curl; die Module kommen von ghcr.io.

    python3 tests/vm.py dist/vm/eduksx-suite-<Version>-vm.qcow2
"""
import codecs
import json
import re
import socket
import subprocess
import sys
import tempfile
import threading
import time
from pathlib import Path

PASSWORT = "nur-fuer-die-probe"
ORT = Path(tempfile.mkdtemp(prefix="eduksx-vm."))


class VM:
    """Eine laufende VM mit ihrer seriellen Konsole; Änderungen landen in einer eigenen Schicht über der Vorlage."""

    def __init__(self, platte: Path) -> None:
        self.text = ""
        konsole = ORT / "konsole"
        konsole.unlink(missing_ok=True)
        self.prozess = subprocess.Popen(
            ["qemu-system-x86_64", "-accel", "kvm", "-cpu", "host", "-smp", "2", "-m", "4096", "-display", "none",
             "-device", "virtio-scsi-pci", "-drive", f"if=none,id=p,file={platte},format=qcow2", "-device", "scsi-hd,drive=p",
             "-nic", "user,model=virtio-net-pci,hostfwd=tcp:127.0.0.1:18443-:8443,hostfwd=tcp:127.0.0.1:18444-:443",
             "-serial", f"unix:{konsole},server=on,wait=on"])
        while not konsole.exists():
            time.sleep(0.1)
        self.leitung = socket.socket(socket.AF_UNIX)
        self.leitung.connect(str(konsole))
        threading.Thread(target=self.lesen, daemon=True).start()

    def lesen(self) -> None:
        zeichen = codecs.getincrementaldecoder("utf-8")("replace")
        while daten := self.leitung.recv(4096):
            self.text += re.sub(r"\x1b\[[0-9;?]*[A-Za-z]", "", zeichen.decode(daten))

    def warten(self, muster: str, sekunden: int, ab: int = 0) -> re.Match:
        ende = time.time() + sekunden
        while time.time() < ende:
            if treffer := re.search(muster, self.text[ab:]):
                return treffer
            time.sleep(1)
        raise SystemExit(f"✗ «{muster}» erscheint nicht auf der Konsole:\n{self.text[-3000:]}")

    def tippen(self, zeile: str) -> int:
        stelle = len(self.text)
        self.leitung.sendall(zeile.encode() + b"\n")
        return stelle


def curl(*teile: str) -> str:
    return subprocess.run(["curl", "-sk", "--max-time", "20", *teile], stdout=subprocess.PIPE, text=True, check=False).stdout


def api(pfad: str, daten: dict | None = None) -> str:
    koerper = [] if daten is None else ["-H", "Content-Type: application/json", "-d", json.dumps(daten)]
    return curl("-b", f"{ORT}/keks", "-c", f"{ORT}/keks", *koerper, f"https://127.0.0.1:18443{pfad}")


def seite(name: str, pfad: str) -> str:
    return curl("--resolve", f"{name}:18444:127.0.0.1", "-o", "/dev/null", "-w", "%{http_code}", f"https://{name}:18444{pfad}")


def pruefe(gut: object, was: str) -> None:
    if not gut:
        raise SystemExit(f"✗ {was}")
    print(f"✓ {was}", flush=True)


def bis(probe, sekunden: int) -> bool:
    ende = time.time() + sekunden
    while time.time() < ende:
        if probe():
            return True
        time.sleep(3)
    return False


def main() -> None:
    platte = ORT / "platte.qcow2"
    # Grösser als die Vorlage, wie wenn die Schule der VM mehr Platz gibt
    subprocess.run(["qemu-img", "create", "-q", "-f", "qcow2", "-b", str(Path(sys.argv[1]).resolve()), "-F", "qcow2", str(platte), "50G"], check=True)
    vm = VM(platte)
    code = vm.warten(r"https://[0-9.]+:8443[\s\S]*?Einrichtungscode\s+([A-Z0-9]{4}-[A-Z0-9]{4})", 240)[1]
    print("✓ Konsole zeigt Adresse und Einrichtungscode", flush=True)
    pruefe("EduKSX" in api("/"), "Seite der Einrichtung")
    api("/api/anmelden", {"code": code})
    stand = json.loads(api("/api/stand"))
    pruefe(stand["zustand"] == "offen", "Anmeldung mit dem Code")
    antwort = api("/api/einrichten", {
        "domain": "suite.example", "email": "informatik@schule.example", "module": [m["schluessel"] for m in stand["module"]],
        "tls": "intern", "datenbank": "postgres", "sicherung": "", "passwort": PASSWORT})
    pruefe(antwort == '{"fehler": {}}', f"Angaben angenommen {antwort}")

    def zustand() -> dict:
        try:
            return json.loads(api("/api/stand"))
        except ValueError:
            return {"zustand": "laeuft"}
    bis(lambda: zustand()["zustand"] != "laeuft", 900)
    stand = zustand()
    pruefe(stand["zustand"] == "blatt", "Eingerichtet" if stand["zustand"] == "blatt" else "\n".join([*stand["protokoll"], stand["fehler"]]))
    pruefe(re.search(r"Schlüssel der Sicherung \S{20,}", stand["blatt"]), "Wiederherstellungsblatt")
    pruefe(stand["blatt"].count("Einmalpasswort  ") == len(stand["module"]), "Einmalpasswort je Modul")
    for m in stand["module"]:
        pruefe(seite(f"{m['schluessel']}.suite.example", "/") in ("200", "302"), f"{m['name']} läuft")
    api("/api/bestaetigen", {})
    pruefe(bis(lambda: not api("/"), 30), "Einrichtung ist ausgeschaltet")

    vm.warten(r"EduKSX-Suite: https://suite\.example", 30)
    vm.tippen("")
    ab = vm.tippen("eduksx")
    vm.warten("Password:", 30, ab)
    vm.tippen(PASSWORT)
    vm.warten(r"eduksx@eduksx", 60, ab)
    ab = vm.tippen(f"echo {PASSWORT} | sudo -S sh -c 'df --output=size -BG / | tail -n 1; ls /home /etc/ssh/ssh_host_ed25519_key; systemctl is-enabled ssh; eduksx status; echo FER''TIG'")
    vm.warten("FERTIG", 90, ab)
    ausgabe = vm.text[ab:]
    print(ausgabe, flush=True)
    pruefe(int(re.search(r"\s(\d+)G\s", ausgabe)[1]) >= 46, "Vergrösserte Platte genutzt")
    pruefe("packer" not in ausgabe, "Benutzer des Baus gelöscht")
    pruefe("disabled" in ausgabe, "SSH ist ausgeschaltet")

    vm.tippen(f"echo {PASSWORT} | sudo -S poweroff")
    vm.prozess.wait(120)
    vm = VM(platte)
    pruefe(bis(lambda: all(seite(f"{m['schluessel']}.suite.example", "/") in ("200", "302") for m in stand["module"]), 300), "Nach dem Neustart läuft alles wieder")
    pruefe(not api("/"), "Einrichtung bleibt ausgeschaltet")
    vm.prozess.kill()


if __name__ == "__main__":
    main()
