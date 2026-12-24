# Gesammelte Fragen zur EduKSX-Suite

Stand: 24.12.2026. Im Auftrag selbst entschieden, damit die Arbeit weitergeht. Jede Zeile lässt sich noch ändern. «Offen» heisst:
Deine Antwort fehlt noch, der Prototyp läuft mit der Annahme.

| Nr. | Frage | So umgesetzt | Folge einer anderen Antwort | Status |
|---|---|---|---|---|
| F1 | Darf die Registry mit echten Personendaten auf SQLite laufen? Selbst-Hosting sagt SQLite, die Registry empfiehlt PostgreSQL. | beides wählbar, Vorgabe SQLite; die Anleitung empfiehlt PostgreSQL für die Registry | PostgreSQL als Vorgabe oder Pflicht mit der Registry | Offen |
| F2 | Ist die Vorabkontrolle bzw. DSFA für die Suite nötig, und wer macht sie? | Hinweis in der Anleitung: keine echten Daten | – | Offen |
| F3 | Eigene Adresse je Modul (`glossary.eduksx.schule.ch`)? Braucht einen DNS-Eintrag mit `*`. | ja | Unterordner bräuchten Änderungen in jedem Modul | Offen |
| F4 | Kann die Registry Images mit Versionsnummer veröffentlichen? | Stand von `main` vom 23.12.2026 mit Digest | Für das Release sollte eine freigegebene Version drin sein | Offen |
| F5 | Soll Codex als nächstes Modul dazukommen? | vorbereitet, wartet auf ein Image (#19) | – | Offen |
| F6 | Gehören Intranet und Connectors ins Bundle? | nein | je ein Compose-Baustein, Connectors mit eigenem Vertrag | Offen |
| F7 | Bleibt es bei einem Konto je Modul? | ja, wie SH-E1 beschlossen | gemeinsame Anmeldung wäre eine Änderung am Konzept in EduKSX-Architektur | Offen |
| F8 | Bleibt die erste Version 2026.11.0, obwohl es Dezember ist? | unverändert, `VERSION` nicht angefasst | nur `VERSION` und Meilenstein | Offen |
| F9 | Soll am Release auch ein Paket mit allen Images für Server ohne Internet hängen? | nein, selbst baubar | grosse Datei und längere Läufe | Offen |
| F10 | Ist der Ordner `versionen/` statt eines festen Compose-Ordners in Ordnung? | ja (Konzept S5) | Anpassung in EduKSX-Architektur §4.1 nachführen | Offen |
| F11 | Braucht es arm64? | nein, die Module gibt es nur für amd64 | alle Module müssten arm64 bauen | Offen |
| F12 | Sollen alle Module im Bundle auf dem gleichen Stand von EduKSX-Core sein? Glossary 0.23.0 enthält 0.9.0, die Registry 0.12.0-beta.12. | nein, jedes Modul bringt seinen eigenen mit | erst mit Glossary 0.24.0 veröffentlichen | Offen |
| F13 | Ist in PostgreSQL eine eigene Datenbank je Modul in Ordnung? SH-E4 sagt «ein Schema je Modul». | ja (Konzept S16), weil die Registry das Schema `public` erwartet | Registry anpassen; sonst SH-E4 in EduKSX-Architektur nachführen | Offen |
| F14 | Wer erhält das Protokollpaket, und mit welchem Schlüssel wird es verschlüsselt? | Befehl vorhanden, ohne Schlüssel lehnt das Modul ab | öffentlicher Schlüssel des Supports kommt als `EDUKSX_SUPPORT_PUBLIC_KEY` ins Paket | Offen |
| F15 | Soll der Server mit der VM-Vorlage nach Sicherheitsupdates nachts selbst neu starten? | ja, um 4.30 Uhr, nur wenn nötig | von Hand neu starten | Offen |
| F16 | Welche Virtualisierung hat die erste Schule? | alle drei Formate werden gebaut | nicht gebrauchte Formate weglassen, der Bau wird kürzer | Offen |
