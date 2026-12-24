# Changelog – EduKSX-Suite

Format angelehnt an [Keep a Changelog](https://keepachangelog.com/de/), Versionen nach
[Semantic Versioning](https://semver.org/lang/de/) (MAJOR.MINOR.PATCH). Neue Einträge kommen laufend unter
**Unveröffentlicht**; `python3 .github/blueprint/release.py set X.Y.Z --commit` macht daraus eine Version.

## [Unveröffentlicht]

### Hinzugefügt
- Bundle aus EduKSX-Glossary und EduKSX-Registry: Modulkatalog `suite.toml`, Sperrdatei mit Digests und ein Build, der ein
  reproduzierbares Paket ergibt (#2, #15).
- Installer `install.sh`: ein Befehl, mit Rückfragen oder Antwortdatei; prüft Prüfsumme und Signatur (#3).
- Befehl `eduksx`: Module dazuschalten, sichern, wiederherstellen, aktualisieren, Wiederherstellungsblatt (#4, #5).
- Sicherung täglich und vor jedem Update mit restic, monatlicher Wiederherstellungstest, eigenes Löschregister (#5).
- Updates: Korrekturen automatisch, bei einem Fehler zurück auf die vorherige Version und ihre Daten (#4).
- Startseite mit allen Modulen und Seite «System» aus den Bausteinen von EduKSX-UI, dazu eine Wartungsseite (#16).
- `eduksx admin` schreibt das Einmalpasswort des ersten Kontos in eine Datei, die nur root lesen darf (#23).
- Testanwendung auf dem eigenen Rechner: `lokal-testen.bat` bzw. `lokal-testen.sh`, braucht nur Docker (#24).
- VM-Vorlage für VMware, Hyper-V und Proxmox: Beim ersten Start richtet die Schule die Suite im Browser ein (#6).
- PostgreSQL beim Installieren zur Wahl, je Modul mit eigener Datenbank und eigenem Benutzer (#20).
- E-Mail an die verantwortliche Person, wenn Sicherung, Test oder Update fehlschlägt; `eduksx mail-test` (#21).
- Das Löschregister wird wenige Minuten nach jeder Löschung gesichert. Ohne passendes Register lehnt die Suite eine Wiederherstellung
  ab (#22).
- Notfallwege `eduksx notfall` und Protokollpaket für den Support (#10).
- Workflow `probe`: baut, installiert und prüft das Paket mit Attrappen und mit den echten Modulen (#7).
- Konzept, Anleitung und gesammelte Fragen (#8, #14).
- Blueprint 0.16.0 (#17).
- Projektstart mit dem GitHub-Blueprint: Steckbrief `docs/PROJEKTSTART.md` (bestätigt 14.11.2026), Konfiguration
  `.github/blueprint.toml`, Workflows, Vorlagen, Lizenz AGPL-3.0-or-later, `VERSION` 2026.11.0
  (Refs MarkusKeller8200/EduKSX-Architektur#51).
- Vorläufiger Prüfbefehl `sh tests/pruefen.sh` (Syntax und shellcheck der Shell-Skripte).
