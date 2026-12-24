# EduKSX-Suite – Projektstand

> Stand 24.12.2026: Prototyp des Bundles mit Glossary und Registry auf `main` (PR #18), noch kein Release. Als Nächstes: Fragen in
> [FRAGEN.md](FRAGEN.md) beantworten, Test durch Projektverantwortliche:r.

## Umgesetzt

| Bereich | Stand | Seit Version | Konzept |
|---|---|---|---|
| GitHub-Ablauf | Blueprint 0.16.0; «Einstellungen anwenden» scheitert noch: Dem Token fehlt eine Berechtigung (24.12.2026) | – | Blueprint |
| Modulkatalog, Digests, Build (#2, #15) | Im Test | – | KONZEPT-SUITE §2, §4 |
| Installer (#3) | Im Test | – | Selbst-Hosting §4.1 |
| Updates mit Rücksprung (#4) | Im Test; zwischen zwei echten Versionen noch nicht möglich | – | Selbst-Hosting §4.2 |
| Sicherung, Wiederherstellung, Löschregister (#5) | Im Test; Register nur täglich gesichert (#22) | – | Selbst-Hosting §4.3a |
| Startseite und «System» mit EduKSX-UI (#16) | Im Test | – | KONZEPT-SUITE S2, S12 |
| Einmalpasswort-Datei (#23) | Im Test | – | KONZEPT-SUITE S14 |
| Testanwendung auf dem eigenen Rechner (#24) | Im Test; am 24.12.2026 unter Windows gestartet | – | KONZEPT-SUITE S15 |
| Workflow `probe` (#7) | Im Test; Signatur auf `main` geprüft | – | KONZEPT-SUITE §5 |
| Anleitung (#8) | Im Test | – | – |

## Offen bzw. geplant

- `triage`: #6 VM-Vorlage, #10 Abgleich mit Architektur 0.4.0, #19 Codex, #20 PostgreSQL, #21 E-Mail bei Fehlern, #22 Löschregister
  sofort sichern, #25 Modulwechsel in den Modulen
- Sammlungen Fehler / Verbesserungen / Funktionen: nur nach Freigabe

## Technik

- POSIX-Shell (dash und busybox), Python-Standardbibliothek für den Bau, Docker Compose, Caddy, restic, cosign.
- Aufbau: `suite.toml` und `suite.lock.json` (was drin ist), `werkzeuge/` (Bau), `oberflaeche/` (Startseite, React mit
  `@eduksx/ui`), `paket/` (was beim Kunden landet), `lokal/` (Testanwendung), `tests/`.
- Prüfen: `sh tests/pruefen.sh`; ganz: `sudo sh tests/probe.sh betrieb`, `update`, `echt`
