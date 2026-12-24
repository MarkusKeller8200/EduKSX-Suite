# EduKSX-Suite – Projektstand

> Stand 24.12.2026: Prototyp des Bundles mit Glossary und Registry auf `main` (PR #18), noch kein Release. Als Nächstes: Fragen in
> [FRAGEN.md](FRAGEN.md) beantworten, Test durch Projektverantwortliche:r.

## Umgesetzt

| Bereich | Stand | Seit Version | Konzept |
|---|---|---|---|
| GitHub-Ablauf | Blueprint 0.16.0; «Einstellungen anwenden» lief am 24.12.2026, Rulesets aktiv | – | Blueprint |
| Modulkatalog, Digests, Build (#2, #15) | Im Test | – | KONZEPT-SUITE §2, §4 |
| Installer (#3) | Im Test | – | Selbst-Hosting §4.1 |
| Updates mit Rücksprung (#4) | Im Test; zwischen zwei echten Versionen noch nicht möglich | – | Selbst-Hosting §4.2 |
| Sicherung, Wiederherstellung, Löschregister (#5, #22) | Im Test | – | Selbst-Hosting §4.3a |
| Startseite und «System» mit EduKSX-UI (#16) | Im Test | – | KONZEPT-SUITE S2, S12 |
| Einmalpasswort-Datei (#23) | Im Test | – | KONZEPT-SUITE S14 |
| Testanwendung auf dem eigenen Rechner (#24) | Im Test; am 24.12.2026 unter Windows gestartet | – | KONZEPT-SUITE S15 |
| PostgreSQL zur Wahl (#20) | Im Test | – | KONZEPT-SUITE S8, S16 |
| Meldung per E-Mail (#21) | Im Test | – | KONZEPT-SUITE S18 |
| Notfallwege, Protokollpaket (#10) | Im Test; Leitstand und Schlüssel des Supports offen | – | KONZEPT-SUITE S19 |
| VM-Vorlage mit Einrichtung im Browser (#6) | Im Test; Import in VMware, Hyper-V und Proxmox noch nicht geprüft | – | KONZEPT-SUITE S20 bis S22 |
| Workflow `probe` (#7) | Im Test; Signatur auf `main` geprüft | – | KONZEPT-SUITE §5 |
| Anleitung (#8) | Im Test | – | – |

## Offen bzw. geplant

- `triage`: #19 Codex (wartet auf ein Image), #25 Modulwechsel in den Modulen (wartet auf EduKSX-Core #522), #28 DSFA
- Sammlungen Fehler / Verbesserungen / Funktionen: nur nach Freigabe

## Technik

- POSIX-Shell (dash und busybox), Python-Standardbibliothek für Bau und Einrichtung der VM, Packer, Docker Compose, Caddy, restic, cosign.
- Aufbau: `suite.toml` und `suite.lock.json` (was drin ist), `werkzeuge/` (Bau), `oberflaeche/` (Startseite, React mit
  `@eduksx/ui`), `paket/` (was beim Kunden landet), `lokal/` (Testanwendung), `vm/` (VM-Vorlage), `tests/`.
- Prüfen: `sh tests/pruefen.sh`; ganz: `sudo sh tests/probe.sh betrieb`, `update`, `echt`
