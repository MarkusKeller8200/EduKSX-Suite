"""OVA aus werkzeuge/abbild.py: Aufbau und Prüfsummen, wie VMware sie beim Import liest (ohne qemu)."""
import hashlib
import sys
import tarfile
import tempfile
import unittest
import xml.etree.ElementTree as ET
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "werkzeuge"))
import abbild  # noqa: E402

OVF = "{http://schemas.dmtf.org/ovf/envelope/1}"


class Ova(unittest.TestCase):
    def test_aufbau_und_pruefsummen(self):
        with tempfile.TemporaryDirectory() as tmp:
            vmdk = Path(tmp) / "roh.vmdk"
            vmdk.write_bytes(b"platte" * 100)
            ziel = Path(tmp) / "suite.ova"
            abbild.ova(vmdk, 40 * 1024**3, "2026.11.0", ziel)
            with tarfile.open(ziel) as tar:
                self.assertEqual(tar.getnames(), ["suite.ovf", "suite.mf", "suite.vmdk"])
                inhalt = {n: tar.extractfile(n).read() for n in tar.getnames()}
        for zeile in inhalt["suite.mf"].decode().splitlines():
            name, summe = zeile.removeprefix("SHA256(").split(")= ")
            self.assertEqual(hashlib.sha256(inhalt[name]).hexdigest(), summe)
        datei = ET.fromstring(inhalt["suite.ovf"]).find(f"{OVF}References/{OVF}File")
        self.assertEqual(datei.get(f"{OVF}href"), "suite.vmdk")
        self.assertEqual(datei.get(f"{OVF}size"), "600")


if __name__ == "__main__":
    unittest.main()
