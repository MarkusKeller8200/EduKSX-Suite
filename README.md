# EduKSX-Suite

Verteilpaket für das Selbst-Hosting der EduKSX-Module: Installer mit einem Befehl, VM-Vorlage, Compose-Grundgerüst, Update-Dienst und Sicherung, damit eine Schule oder Gemeinde die Module ohne Docker-Kenntnisse auf einem eigenen Server betreibt.

## Stand

**Prototyp, noch kein Release.** Das Bundle enthält EduKSX-Glossary und EduKSX-Registry: ein Paket mit einer Versionsnummer,
installiert mit einem Befehl, mit Startseite, täglicher Sicherung und Updates, die bei einem Fehler zurückspringen. Bitte nur mit
erfundenen Daten ausprobieren.

| Dokument | Inhalt |
|---|---|
| [Anleitung](docs/SELBST-HOSTEN.md) | installieren und betreiben |
| [Konzept](docs/KONZEPT-SUITE.md) | was «ein Bundle» heisst, Module, Entscheide, Grenzen |
| [Fragen](docs/FRAGEN.md) | selbst getroffene Annahmen, die noch bestätigt werden |

## Ausprobieren

Mit Docker Desktop: `lokal-testen.bat` doppelklicken (macOS und Linux: `sh lokal-testen.sh`), danach
<http://eduksx.localhost:8480> öffnen. Die Zugangsdaten stehen in `einmalpasswort.txt`
([Anleitung](docs/SELBST-HOSTEN.md#zuerst-auf-dem-eigenen-rechner-ausprobieren)).

## Bauen und prüfen

```sh
npm --prefix oberflaeche ci && npm --prefix oberflaeche run build   # Startseite
python3 werkzeuge/bauen.py          # dist/eduksx-suite-<Version>.tar.gz und install.sh
sh tests/pruefen.sh                 # schnelle Prüfungen
sudo sh tests/probe.sh betrieb      # installieren, sichern, wiederherstellen (Docker nötig)
sudo sh tests/probe.sh update       # aktualisieren und zurückspringen
```

## Mitmachen

Fehler, Verbesserungen und Ideen bitte über die Issue-Formulare melden. Wie Meldungen freigegeben und umgesetzt
werden, steht in [CONTRIBUTING.md](CONTRIBUTING.md) und [docs/GITHUB-ABLAUF.md](docs/GITHUB-ABLAUF.md).
Sicherheitslücken bitte nicht öffentlich melden, sondern wie in [SECURITY.md](SECURITY.md) beschrieben.

## Versionen

Änderungen stehen im [CHANGELOG.md](CHANGELOG.md). Releases entstehen nach Freigabe automatisch (`VERSION`,
Workflow `release.yml`).

## Lizenz

[AGPL-3.0-or-later](LICENSE) – wie die EduKSX-Module.
