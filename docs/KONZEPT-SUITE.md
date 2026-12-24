# Konzept: EduKSX-Suite, alle Module als ein Bundle (#14)

Stand: 2026-12-24 (Meilenstein «2026.11.0 – Probe») · Status: **IN ARBEIT**

Grundlage ist das Konzept Selbst-Hosting in EduKSX-Architektur (`docs/KONZEPT-SELBSTHOSTING.md`, SH-E1 bis SH-E12, BESCHLOSSEN
13.11.2026). Dieses Dokument legt fest, wie die Suite es umsetzt. Offene Fragen stehen in [FRAGEN.md](FRAGEN.md).

**Verbindlichkeit:** BESCHLOSSEN (von Projektverantwortliche:r), EMPFOHLEN (im Auftrag vom 24.12.2026 selbst entschieden,
noch nicht bestätigt), OFFEN, ZU PRÜFEN. **Umsetzung:** Offen, In Arbeit, Im Test, 🟢 Erledigt.

## 1. Ziel

Auftrag vom 24.12.2026: Die Module von EduKSX werden zu einem Bundle zusammengeführt, das als eins gebaut und ausgeliefert
wird. Eine Schule installiert ein Paket mit einer Versionsnummer und erhält alle Module, die sie braucht.

**Nichtziele:** kein Anwendungscode der Module in diesem Repository, kein Ident und kein Edulog vor Ort, kein Kubernetes, keine
Variante ohne Docker (Steckbrief vom 14.11.2026, BESCHLOSSEN).

## 2. Was «ein Bundle» heisst

| Variante | Beurteilung |
|---|---|
| A: ein einziges Image mit allen Modulen | Ein Fehler trifft alle Module, jede Änderung baut alles neu, alle Module teilen sich Rechte und Daten. Widerspricht «ein Image je Modul» (Plattform §6). |
| **B: ein Paket, das die Images der Module festlegt** | Ein Build, eine Version, eine Datei, ein Installer. Die Module bleiben getrennt und werden weiter in ihren Repositorys gebaut und geprüft. |
| C: alle Module in ein Repository verschieben | Gibt das bestehende Vorgehen mit einem Repository je Modul auf, ohne dass die Schule etwas davon hat. |

Gewählt ist **B** (EMPFOHLEN). Für die Schule ist es ein Produkt, für die Entwicklung bleiben es Module.

```text
suite.toml            welche Module, welche Version
   │  sperren.py      Digest jedes Images holen
suite.lock.json       genau diese Images, nichts anderes
   │  bauen.py        ein Lauf, gleiche Eingabe gibt gleiche Datei
eduksx-suite-2026.11.0.tar.gz  + Prüfsumme + Signatur
   │  install.sh      ein Befehl auf dem Server
Startseite · Glossary · Registry · Sicherung · Updates
```

## 3. Entscheide

| Nr. | Frage | Entscheid | Stufe | Umsetzung |
|---|---|---|---|---|
| S1 | Form des Bundles | Variante B: Paket mit festgelegten Images | EMPFOHLEN | Im Test |
| S2 | Adressen | je Modul eine eigene (`glossary.eduksx.schule.ch`), Startseite auf der Hauptadresse. Unterordner bräuchten Änderungen in jedem Modul und würden Cookies vermischen | EMPFOHLEN | Im Test |
| S3 | Module im ersten Bundle | Glossary und Registry: beide veröffentlichen signierte Images | EMPFOHLEN | Im Test |
| S4 | Trennung | je Modul ein eigenes Netz, eigene Daten und eigene Schlüssel; Module sehen einander nicht | EMPFOHLEN | Im Test |
| S5 | Ablage der Versionen | jede Version in `versionen/<Version>/`; ein Update schaltet um, der Rücksprung schaltet zurück. Verfeinert Selbst-Hosting §4.1 | EMPFOHLEN | Im Test |
| S6 | Zugriff auf Docker | nur der Container «dienst», nie ein Modul und nie eine Webseite. Er nimmt keine Anfragen aus dem Netz entgegen | EMPFOHLEN | Im Test |
| S7 | Echtheit | Paket und Modul-Images sind mit cosign signiert; Installer und Update lehnen alles andere ab | EMPFOHLEN | Im Test |
| S8 | Datenbank | SQLite je Modul, PostgreSQL beim Installieren zur Wahl | BESCHLOSSEN (SH-E4) | Im Test |
| S9 | Updates | Korrekturen automatisch, alles andere auf Befehl | BESCHLOSSEN (SH-E5) | Im Test |
| S10 | Sicherung | täglich und vor jedem Update, monatlicher Test | BESCHLOSSEN (SH-E6) | Im Test |
| S11 | Anmeldung | je Modul ein eigenes Konto, wie SH-E1 | BESCHLOSSEN (SH-E1) | Im Test |
| S12 | Oberfläche | Startseite und «System» aus `@eduksx/ui` (`oberflaeche/`), nichts nachgebaut. Nur die Wartungsseite ist eigenes HTML: Sie erscheint unter der Adresse eines Moduls und darf nichts nachladen | EMPFOHLEN | Im Test |
| S13 | Core | Die Suite enthält keinen eigenen PHP-Code der Module. EduKSX-Core steckt in jedem Modul-Image; die Suite nutzt davon `/health` und das Löschregister | EMPFOHLEN | Im Test |
| S14 | Erstes Konto | Einmalpasswort in einer Datei je Modul, nur für root lesbar, nicht in der Sicherung | EMPFOHLEN | Im Test |
| S15 | Testanwendung | gleiches Paket und gleicher Installer auf dem eigenen Rechner, ohne HTTPS, nur auf `127.0.0.1` | EMPFOHLEN | Im Test |
| S16 | Trennung in PostgreSQL | ein Server, je Modul eine eigene Datenbank und ein eigener Benutzer. **Abweichung von SH-E4** («ein Schema je Modul»): Die Registry erwartet das Schema `public`, und eigene Datenbanken trennen strenger | EMPFOHLEN, in EduKSX-Architektur nachzuführen | Im Test |
| S17 | Löschregister | nach jeder Löschung innert weniger Minuten gesichert; jedes Register hat eine Kennung, ohne passendes Register keine Wiederherstellung | BESCHLOSSEN (Selbst-Hosting §4.3a) | Im Test |
| S18 | Meldung bei Fehlern | E-Mail an die verantwortliche Person, höchstens eine je Vorgang und Tag, ohne Personendaten | EMPFOHLEN | Im Test |
| S19 | Notfallwege | N1 bis N4 und N6 als Befehl `eduksx notfall`; der bisherige Stand bleibt beiseite liegen | BESCHLOSSEN (Architektur, KONZEPT-NOTFALL) | Im Test |
| S20 | VM-Vorlage | Ubuntu 24.04 LTS mit Docker aus Ubuntu und dem Paket, ohne Images der Module (kleiner, Digest gilt trotzdem) | BESCHLOSSEN (SH-E11), Ausführung EMPFOHLEN | Im Test |
| S21 | Erster Start der VM | Einrichtung im Browser auf Port 8443, nur mit dem Code von der Konsole; danach für immer ausgeschaltet. SSH ist aus, ein festes Passwort gibt es nie | EMPFOHLEN | Im Test |
| S22 | Bau der VM | eigener Workflow `vm` statt «installer» des Blueprints, weil dieser auf Desktop-Programme ausgelegt ist | EMPFOHLEN | Im Test |

## 4. Module

### 4.1 Vertrag zwischen Suite und Modul

Ein Modul passt ins Bundle, wenn sein Image diese Punkte erfüllt. Glossary und Registry tun es bereits.

- signiertes Image auf ghcr.io, Webserver auf Port 80, `/up` und `/health` nach API-Standard, HEALTHCHECK im Image
- Daten nur unter `/var/www/html/storage`, Betrieb als Benutzer 33, Rollen Web, `worker` und `scheduler` aus demselben Image
- Geheimnisse über `NAME_FILE`, Migrationen beim Start
- Löschregister des Core mit `eduksx:loeschregister --einrichten` und `--anwenden`

### 4.2 Neues Modul aufnehmen

1. Abschnitt `[[modul]]` in `suite.toml` ergänzen.
2. `paket/module/<schluessel>.yaml` und `paket/module/postgres/<schluessel>.yaml` nach dem Muster von Glossary anlegen, das Logo kommt aus EduKSX-UI.
3. In `paket/eduksx` beim Befehl `admin` eintragen, wie das erste Konto entsteht.
4. `python3 werkzeuge/sperren.py`, danach `sh tests/pruefen.sh`. Der Workflow `probe` installiert das Modul mit.

Eine neue Version eines Moduls braucht nur den neuen `tag` und Schritt 4.

### 4.3 Stand der Module

| Modul | Im Bundle | Grund | Status |
|---|---|---|---|
| Glossary 0.23.0 | ja | signiertes Image, enthält EduKSX-Core 0.9.0 | Im Test |
| Registry (Stand 23.12.2026) | ja | signiertes Image, noch ohne Versionsnummer, enthält EduKSX-Core 0.12.0-beta.12 | Im Test |
| Codex | nein | noch kein Image veröffentlicht (#19) | Offen |
| Connectors | nein | eigener Aufbau in Python, Betriebsart im Bundle nicht entschieden | Offen |
| Intranet | nein | privates Repository, noch kein EduKSX-Image | Offen |
| Ident | nein | läuft zentral, nie vor Ort (SH-E1) | 🟢 Erledigt (Entscheid) |
| Portal, Flow, Finance, Planner, Time, Sign, AI, Shop, Connect | nein | Konzept oder noch ohne lauffähigen Code | Offen |

## 5. Bau und Auslieferung

Der Workflow `probe` prüft die Signaturen der Module, baut das Paket, installiert es auf einem frischen Rechner und spielt es
durch. Auf `main` signiert er es. `release.yml` aus dem Blueprint hängt genau dieses Paket ans Release, sobald `VERSION`
freigegeben ist. So wird nie etwas ausgeliefert, das nicht vorher installiert und geprüft wurde.

| Teil der Probe | Was er zeigt | Module |
|---|---|---|
| `betrieb` | Installation, Adressen, Modul dazuschalten, Sicherung, Löschregister, neuer Server, Notfallwege, E-Mail | Attrappen |
| `update` | abgelehnte Pakete, Update aus dem Dienst, Rücksprung bei kaputter Version | Attrappen |
| `echt` | Installation, Anmeldeseiten, Version des Core, erste Konten, Sicherung und Wiederherstellung | Glossary und Registry |
| `lokal` | Testanwendung starten, Anmeldung ohne HTTPS, zweiter Start | Glossary und Registry |

`betrieb`, `update` und `echt` laufen je einmal mit SQLite und mit PostgreSQL.

Der Workflow `vm` baut die VM-Vorlage mit Packer, wandelt sie in qcow2, VHDX und OVA um, startet sie und geht den Weg einer Schule: Code
von der Konsole, Einrichtung mit den echten Modulen, Anmeldung an der Konsole, Neustart. Am Release hängen alle drei Formate mit
Prüfsumme. Den Import in VMware, Hyper-V und Proxmox kann nur eine Person mit diesen Systemen prüfen (ZU PRÜFEN).

Attrappen sind nötig, weil sich eine kaputte Version mit echten Modulen nicht herstellen lässt. Das Update zwischen zwei echten
Versionen lässt sich erst prüfen, wenn es zwei Versionen der Suite gibt (ZU PRÜFEN).

## 6. Sicherheit und Datenschutz

- Auf dem Server entstehen alle Schlüssel; sie verlassen ihn nur auf dem Wiederherstellungsblatt.
- Sicherungen sind verschlüsselt und enthalten keine Sitzungen. Alle Schlüssel der Module liegen verschlüsselt mit darin, der
  Schlüssel der Sicherung selbst nicht.
- Das Löschregister hat eine eigene Ablage. Nach jeder Wiederherstellung löscht die Suite bereits gelöschte Personen erneut.
- Die Startseite kennt nur die Liste der Module. Die Seite «System» ist mit Passwort geschützt und enthält keine Personendaten.
- Meldungen per E-Mail nennen Vorgang und Fehler, nie Personendaten. Passwörter für den Versand gehen nur verschlüsselt über das Netz.
- Sonst meldet die Suite nichts nach aussen. Sie ruft GitHub (Updates), die Registrys der Images und die Prüfstelle der Signaturen auf.

Vor dem Betrieb mit echten Daten ist die Vorabkontrolle bzw. DSFA zu klären ([DATENSCHUTZ.md](DATENSCHUTZ.md), #28, OFFEN).

## 7. Grenzen des Prototyps

| Punkt | Issue | Status |
|---|---|---|
| Import der VM-Vorlage in VMware, Hyper-V und Proxmox | #6 | Offen, braucht diese Systeme |
| Freiwillige Meldung an den Leitstand (SH-E8) | #10 | Offen, es gibt noch keinen Leitstand |
| Protokollpaket: Schlüssel des Supports fehlt noch ([FRAGEN.md](FRAGEN.md) F14) | #10 | Offen |
| Codex | #19 | Offen, noch kein Image |
| Modulwechsel im Kopf von Glossary und Registry (EduKSX-Core #522) | #25 | Offen |
| Links zu Datenschutz und Impressum in der Fusszeile, die EduKSX-UI verlangt: erscheinen erst, wenn die Schule sie in der `.env` setzt | – | Offen |
| Umstellen von SQLite auf PostgreSQL bei einer bestehenden Installation | – | Offen, nicht vorgesehen |

## 8. Issues

| Issue | Inhalt | Status |
|---|---|---|
| #2 | Compose-Grundgerüst | Im Test |
| #3 | Installer | Im Test |
| #4 | Update-Dienst | Im Test |
| #5 | Sicherung und Wiederherstellung | Im Test |
| #6 | VM-Vorlage | In Arbeit |
| #7 | Probe in der CI | Im Test |
| #8 | Anleitung [SELBST-HOSTEN.md](SELBST-HOSTEN.md) | Im Test |
| #10 | Notfallwege, Protokollpaket, Abgleich mit Architektur 0.4.0 | In Arbeit |
| #15 | Ein Build | Im Test |
| #16 | Startseite und «System» | Im Test |
| #20 | PostgreSQL | In Arbeit |
| #21 | Meldung per E-Mail | In Arbeit |
| #22 | Löschregister sofort sichern | In Arbeit |
| #23 | Einmalpasswort-Datei | Im Test |
| #24 | Testanwendung auf dem eigenen Rechner | Im Test |

## 9. Verlauf

- 2026-12-24: Konzept angelegt und als Prototyp umgesetzt.
- 2026-12-24: nach der Prüfung durch Projektverantwortliche:r S12 bis S15 ergänzt; Oberfläche neu mit EduKSX-UI.
- 2026-12-24: S16 bis S22 ergänzt: PostgreSQL, Löschregister, E-Mail, Notfallwege, VM-Vorlage (PR #30).
