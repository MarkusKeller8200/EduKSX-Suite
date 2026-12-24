# EduKSX selbst hosten

Alle EduKSX-Module auf einem eigenen Server, installiert mit einem Befehl. Docker-Kenntnisse sind nicht nötig.

> **Stand: Prototyp.** Es gibt noch kein Release. Bitte nur mit erfundenen Daten ausprobieren, bis Version 2026.11.0
> freigegeben und der Datenschutz geklärt ist ([DATENSCHUTZ.md](https://github.com/MarkusKeller8200/EduKSX-Suite/blob/main/docs/DATENSCHUTZ.md)).

## Zuerst auf dem eigenen Rechner ausprobieren

Dafür genügt [Docker Desktop](https://www.docker.com/products/docker-desktop/). Repository herunterladen, dann unter Windows
`lokal-testen.bat` doppelklicken, unter macOS und Linux `sh lokal-testen.sh` starten. Der erste Start dauert einige Minuten.

- Adresse: <http://eduksx.localhost:8480>, nur auf diesem Rechner erreichbar (Chrome, Edge oder Firefox)
- Zugangsdaten: `einmalpasswort.txt` im gleichen Ordner; die Datei kommt nie ins Repository
- Anhalten: `lokal-testen.bat stop`; die Daten bleiben
- Alles entfernen: anhalten, dann `docker compose -p eduksx-lokal down` und `docker volume rm eduksx-lokal`

Ohne HTTPS und ohne Sicherung ausserhalb des Rechners: nur mit erfundenen Daten.

## 1. Was du brauchst

- Einen Linux-Server oder eine virtuelle Maschine (Ubuntu LTS oder Debian, amd64) mit 2 Prozessorkernen, 4 GB
  Arbeitsspeicher und 50 GB Speicher. Diese Werte sind geschätzt; gemessen wird im Probebetrieb.
- [Docker Engine mit Compose](https://docs.docker.com/engine/install/).
- Eine Adresse, zum Beispiel `eduksx.schule.ch`. Jedes Modul erhält eine eigene Adresse darunter. Trage im DNS zwei Einträge
  auf den Server ein: `eduksx.schule.ch` und `*.eduksx.schule.ch`.
- Einen Ort für die Sicherung ausserhalb des Servers: ein eingebundenes NAS oder einen S3-Speicher in der Schweiz.

## 2. Zertifikat wählen

| Wert | Wann | Was zu tun ist |
|---|---|---|
| `auto` | Der Server ist aus dem Internet erreichbar | Ports 80 und 443 öffnen, das Zertifikat kommt von selbst |
| `intern` | Der Server ist nur im Schulnetz erreichbar | `data/caddy/caddy/pki/authorities/local/root.crt` auf die Geräte verteilen |
| `eigen` | Es gibt ein Zertifikat der Gemeinde | Es muss auch für `*.eduksx.schule.ch` gelten |
| `proxy` | Ein vorhandener Proxy übernimmt HTTPS | Beide Adressen an `127.0.0.1:8080` leiten, mit `X-Forwarded-Proto` und unverändertem `Host` |

Steht der Proxy auf einem anderen Server, gehört `EDUKSX_PROXY_LISTEN=<interne Adresse>:8080` in die `.env`. Der Port darf dann
nur für den Proxy offen sein.

## 3. Installieren

`install.sh` von der [Seite mit den Releases](https://github.com/MarkusKeller8200/EduKSX-Suite/releases) laden, ansehen und
starten:

```sh
less install.sh
sudo sh install.sh
```

Der Installer fragt Adresse, E-Mail, Module, Zertifikat und Ziel der Sicherung. Er prüft Prüfsumme und Signatur des Pakets,
erzeugt alle Schlüssel auf dem Server und startet die Module. Danach:

1. `sudo eduksx blatt` zeigt das Wiederherstellungsblatt. Ausdrucken und sicher ablegen: **Ohne den Schlüssel darauf lässt
   sich keine Sicherung zurückspielen.**
2. `sudo eduksx admin glossary` und `sudo eduksx admin registry` legen das erste Konto je Modul an. Das
   Einmalpasswort steht danach in `/opt/eduksx/einmalpasswort-<modul>.txt`, nur für root lesbar. Anmelden, Passwort ändern,
   Datei löschen.
3. In `/opt/eduksx/einstellungen/alle.env` den E-Mail-Versand eintragen, danach `sudo eduksx start`.

Für die Fusszeile der Startseite lassen sich in der `.env` die Links zu Datenschutz und Impressum der Schule setzen:
`EDUKSX_DATENSCHUTZ_URL` und `EDUKSX_RECHTLICHES_URL`, danach `sudo eduksx start`.

Ohne Rückfragen geht es mit einer Antwortdatei:

```sh
cat > antworten <<'TEXT'
EDUKSX_DOMAIN=eduksx.schule.example
EDUKSX_ADMIN_EMAIL=informatik@schule.example
EDUKSX_MODULE=glossary,registry
EDUKSX_TLS=auto
EDUKSX_SICHERUNG=/mnt/nas/eduksx
TEXT
sudo sh install.sh --antworten antworten
```

Für S3 lautet das Ziel `s3:https://<server>/<bucket>`; dazu kommen `AWS_ACCESS_KEY_ID` und `AWS_SECRET_ACCESS_KEY` in die
Antwortdatei. Muss der Server über einen Proxy ins Internet, kommt `HTTPS_PROXY=http://proxy:3128` dazu. Docker selbst braucht
den Proxy ebenfalls ([Anleitung](https://docs.docker.com/engine/daemon/proxy/)). Lösche die Antwortdatei danach, wenn Schlüssel
darin stehen.

## 4. Betrieb

`https://eduksx.schule.ch` zeigt die Startseite mit allen Modulen. `https://eduksx.schule.ch/system/` zeigt Versionen, letzte
Sicherung und letztes Update; Benutzer und Passwort stehen auf dem Wiederherstellungsblatt.

| Befehl | Wirkung |
|---|---|
| `sudo eduksx status` | Zustand anzeigen |
| `sudo eduksx modul ein registry` | Modul dazuschalten (`aus`: ausschalten, Daten bleiben) |
| `sudo eduksx sichern` | jetzt sichern |
| `sudo eduksx sicherungen` | Sicherungen anzeigen |
| `sudo eduksx wiederherstellen [stand]` | Sicherung zurückspielen |
| `sudo eduksx update [version oder datei]` | aktualisieren |
| `sudo eduksx logs [dienst]` | Protokolle anzeigen |

### Sicherung

Jede Nacht um 2 Uhr und vor jedem Update, verschlüsselt mit restic. Sicherungen der letzten 30 Tage bleiben erhalten. Am
Ersten des Monats wird die neueste Sicherung zur Probe zurückgeholt und geprüft. Sieh regelmässig auf der Seite «System» nach:
Eine Meldung per E-Mail bei Fehlern gibt es noch nicht.

### Updates

Korrekturen (zum Beispiel von 2026.11.0 auf 2026.11.1) kommen nachts um 3 Uhr automatisch. Neue Funktionen kommen nur, wenn du
sie startest: `sudo eduksx update 2027.2.0`. Startet eine neue Version nicht richtig, stellt die Suite die vorherige Version und
die Daten von vor dem Update wieder her. Automatische Updates ausschalten: `EDUKSX_UPDATES=aus` in `/opt/eduksx/.env`.

### Neuer Server

1. In die Antwortdatei zusätzlich `EDUKSX_SICHERUNG_SCHLUESSEL=<Schlüssel vom Wiederherstellungsblatt>` eintragen, Adresse,
   Module und Ziel der Sicherung wie bisher.
2. Installieren, danach `sudo eduksx wiederherstellen`.

Personendaten, die nach der gewählten Sicherung gelöscht wurden, löscht die Suite dabei erneut. Dafür führt sie ein eigenes
Löschregister.

## 5. Ohne Internet

Ein Paket mit allen Images entsteht auf einem Rechner mit Internet und Docker:

```sh
python3 werkzeuge/bauen.py --mit-images
```

Auf dem Server: `sudo sh install.sh --paket eduksx-suite-<Version>-mit-images.tar.gz --ohne-signatur`. Automatische Updates
gehen so nicht; ein neues Paket spielst du mit `eduksx update <datei> --ohne-signatur` ein.

## 6. Wenn etwas nicht läuft

| Anzeichen | Vorgehen |
|---|---|
| «Kurz nicht erreichbar» bleibt länger als 15 Minuten | `sudo eduksx status`, danach `sudo eduksx logs <modul>` |
| Warnung zum Zertifikat | bei `auto`: DNS und Port 80 prüfen; bei `intern`: Stammzertifikat verteilen |
| «Der Schlüssel passt nicht zur bestehenden Sicherung» | Am Ziel liegt eine Sicherung einer anderen Installation: deren Schlüssel oder einen leeren Ordner verwenden |
| «Es läuft gerade ein anderer Vorgang» | Sicherung oder Update abwarten |

## 7. Ordner auf dem Server

Alles liegt in `/opt/eduksx`: `.env` (Einstellungen der Suite), `einstellungen/` (je Modul), `data/` (Daten), `secrets/`
(Schlüssel), `loeschregister/`, `versionen/` (laufende und vorherige Version), `status/` (Protokoll der Vorgänge).
