"""Modulkatalog und Bau des Pakets."""
import copy
import shutil
import sys
import tarfile
import tempfile
import unittest
from pathlib import Path
from unittest import mock

WURZEL = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(WURZEL / "werkzeuge"))
import bauen  # noqa: E402
import katalog  # noqa: E402


class Katalog(unittest.TestCase):
    def test_sperrdatei_passt_zum_katalog(self):
        katalog.abgleichen(katalog.katalog(), katalog.sperre())

    def test_geaenderter_tag_ohne_neuen_digest_wird_abgelehnt(self):
        k = copy.deepcopy(katalog.katalog())
        k["modul"][0]["tag"] = "9.9.9"
        with self.assertRaisesRegex(katalog.KatalogFehler, "sperren.py"):
            katalog.abgleichen(k, katalog.sperre())

    def test_modul_ohne_digest_wird_abgelehnt(self):
        s = katalog.sperre()
        del s["glossary"]
        with self.assertRaisesRegex(katalog.KatalogFehler, "glossary"):
            katalog.abgleichen(katalog.katalog(), s)


class Paket(unittest.TestCase):
    def setUp(self):
        ordner = tempfile.TemporaryDirectory()
        self.addCleanup(ordner.cleanup)
        self.tmp = Path(ordner.name)

    def test_gleicher_stand_gibt_gleiche_datei(self):
        a = bauen.bauen("2026.11.0", self.tmp / "a")
        b = bauen.bauen("2026.11.0", self.tmp / "b")
        self.assertEqual(a.read_bytes(), b.read_bytes())

    def test_images_nur_mit_digest(self):
        with tarfile.open(bauen.bauen("2026.11.0", self.tmp)) as tar:
            zeilen = tar.extractfile("eduksx-suite/suite.env").read().decode().splitlines()
        images = [z for z in zeilen if "_IMAGE=" in z]
        self.assertEqual(len(images), len(katalog.sperre()))
        for zeile in images:
            self.assertRegex(zeile, r"^[A-Z0-9]+_IMAGE=\S+@sha256:[0-9a-f]{64}$")

    def test_installer_kennt_version_und_pruefwerkzeug(self):
        bauen.bauen("2026.11.0", self.tmp)
        text = (self.tmp / "install.sh").read_text(encoding="utf-8")
        self.assertIn('VERSION="2026.11.0"', text)
        self.assertRegex(text, r'COSIGN="\S+@sha256:[0-9a-f]{64}"')

    def test_stempel_bis_zur_freigegebenen_version(self):
        with mock.patch.object(Path, "read_text", return_value="## [Unveröffentlicht]\n\n## [2026.11.0] – 2026-12-31"):
            self.assertEqual([bauen.stufe(v) for v in ("2026.11.0", "2026.11.1", "2026.11.0-beta.1")], ["stabil", "dev", "beta"])

    def test_ohne_gebaute_oberflaeche(self):
        with self.assertRaisesRegex(katalog.KatalogFehler, "Oberfläche"):
            self._mit_kopie(lambda r: shutil.rmtree(r / "oberflaeche/dist"))

    def test_ungueltige_version(self):
        with self.assertRaises(katalog.KatalogFehler):
            bauen.bauen("1.0", self.tmp)

    def _mit_kopie(self, aendern):
        kopie = self.tmp / "repo"
        shutil.copytree(WURZEL, kopie, ignore=shutil.ignore_patterns(".git", "node_modules"))
        aendern(kopie)
        with mock.patch.object(katalog, "WURZEL", kopie):
            bauen.bauen("2026.11.0", self.tmp / "dist")

    def test_modul_ohne_baustein(self):
        with self.assertRaisesRegex(katalog.KatalogFehler, "registry"):
            self._mit_kopie(lambda r: (r / "paket/module/registry.yaml").unlink())

    def test_fremde_datei_im_paketordner(self):
        with self.assertRaisesRegex(katalog.KatalogFehler, "geheim.env"):
            self._mit_kopie(lambda r: (r / "paket/geheim.env").write_text("X=1"))


if __name__ == "__main__":
    unittest.main()
