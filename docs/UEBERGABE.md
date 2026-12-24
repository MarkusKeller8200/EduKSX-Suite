# Übergabe an einen neuen Chat – EduKSX-Suite

Stand: **24.12.2026** – Prototyp des Bundles auf `main` (PR #18); noch kein Release; Meilenstein «2026.11.0 – Probe».
[PROJEKTSTAND.md](PROJEKTSTAND.md) (aktuell), [PROJEKTSTAND-ARCHIV.md](PROJEKTSTAND-ARCHIV.md) (Verlauf), Konzepte in
`docs/KONZEPT-*.md`. Bei jeder Übergabe nachführen.

## Start nächster Chat (Übergabe 24.12.2026)

**Zuerst lesen:** CLAUDE.md → AGENTS.md → dieser Abschnitt → [KONZEPT-SUITE.md](KONZEPT-SUITE.md) → [FRAGEN.md](FRAGEN.md).
Grundlage bleibt EduKSX-Architektur `docs/KONZEPT-SELBSTHOSTING.md` (eingefroren, Änderungen nur dort).

**Offene Issues und ihr Status**

| Issue | Status | Inhalt |
|---|---|---|
| #2, #3, #4, #5, #7, #8, #14, #15, #16, #17, #23, #24 | Im Test | Prototyp, Konzept, Blueprint 0.16.0 (PR #18) |
| #28 | Offen (`triage`) | DSFA bzw. Vorabkontrolle klären, vor echten Daten (Frage F2) |
| #6, #20, #21, #22 | In Arbeit, nach dem Merge Im Test | VM-Vorlage, PostgreSQL, E-Mail bei Fehlern, Löschregister sofort sichern (PR #30) |
| #10 | In Arbeit | Notfallwege und Protokollpaket in PR #30; offen: Meldung an den Leitstand (gibt es noch nicht), Schlüssel des Supports (F14) |
| #19, #25 | Offen (`triage`) | Codex (wartet auf ein Image), Modulwechsel in den Modulen (braucht EduKSX-Core #522) |

**Hinweise für die Arbeit**
- Images der Module liegen auf ghcr.io. In der Claude-Umgebung ist `pkg-containers.githubusercontent.com` gesperrt: `probe.sh echt`
  läuft darum nur auf GitHub, `betrieb` und `update` auch lokal.
- `bauen.py` verlangt eine aktuelle `oberflaeche/dist`: `npm --prefix oberflaeche ci && npm --prefix oberflaeche run build`.
- Dependabot findet `oberflaeche/package.json` noch nicht (my-github-blueprint #241): `@eduksx/ui` und die übrigen Pakete von Hand
  heben. Bekannte Lücken meldet der Workflow `abhaengigkeiten-pruefen`.
- PostgreSQL: Abweichung von SH-E4 (S16, F13) ist in EduKSX-Architektur noch nicht nachgeführt.
- Workflow `vm` braucht KVM und läuft nur auf GitHub, bei Pull Requests nur nach Änderungen an der Vorlage. Den Assistenten allein prüft
  `tests/test_einrichtung.py`.
- `probe.yml` nicht umbenennen: Der Dateiname steht in der Signatur, die Installationen prüfen.
- In `paket/eduksx` gibt es keine lokalen Variablen (POSIX): Hilfsfunktionen brauchen eigene Namen, nie `$m`.
- Einstellungen auf GitHub: Secret `BLUEPRINT_ADMIN_TOKEN` und die Liste «Von Hand» des Blueprints sind erledigt, «Einstellungen
  anwenden» lief am 24.12.2026. `main` ist durch ein Ruleset geschützt, Actions laufen nur mit gepinntem Commit. Bricht der
  Workflow mit 403 ab, fehlt das Repository in der Liste des Tokens.
- GitHub schliesst verknüpfte Issues beim Merge: In PRs nur «Refs #n» schreiben, wenn ein Issue bis zum Test offen bleiben soll.
- Schutzbedarf «vertraulich», Repo aber öffentlich: nur Code, nur erfundene Testdaten.

**Arbeitsregeln** (siehe AGENTS.md)
- Jedes Thema aus dem Chat → Issue mit Testliste; Status `_1 bereit` → `_2 in Arbeit` → `_3 Beta-Test`.
- Verbesserungen aus dem Test nur als Issue anlegen; umsetzen erst nach Freigabe.
- Releases nur nach ausdrücklicher Freigabe; `VERSION`, Tags und Releases nicht anfassen.
- Löschen nur nach Rückfrage.

## Sitzungen

### Sitzung 24.12.2026 – Bundle

- Auftrag: Module zu einem Bundle zusammenführen, Konzept und Prototyp selbständig, Fragen sammeln.
- Blueprint 0.16.0, Konzept, Paket, Installer, Sicherung, Update, Startseite, Workflow `probe`; Issues #14 bis #17 und #19 bis #22.
- Prüfauftrag: Oberfläche neu mit EduKSX-UI, Einmalpasswort-Datei (#23), Testanwendung auf dem eigenen Rechner (#24), #25.
- Auftrag «Rest aus dem Konzept»: PostgreSQL, Löschregister, E-Mail, Notfallwege, VM-Vorlage (#6, #10, #20 bis #22).

### Sitzung 14.11.2026 (00:03–00:30) – Projektstart

- Auftrag EduKSX-Architektur #51; Start-Checkliste beantwortet, Steckbrief bestätigt, `apply.py` angewendet.
- Issues #2–#8 im Meilenstein «2026.11.0 – Probe» angelegt.

## Entscheide

- Entscheid 14.11.2026: Lizenz AGPL-3.0-or-later (wie die Module, Plattform §9.7).
- Entscheid 14.11.2026: POSIX-Shell für Installer, Update-Dienst und Sicherung (Glossary-Muster).
- Entscheid 14.11.2026: Kalenderversion in `VERSION`, Start 2026.11.0 (SH-E10), Korrekturen .1, .2 …
- Entscheid 14.11.2026: Daten besonders schützenswert, Schutzbedarf «vertraulich»; Repository bleibt öffentlich.
