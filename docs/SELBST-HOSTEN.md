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

### Als fertige virtuelle Maschine

Am einfachsten, wenn die Schule VMware, Hyper-V oder Proxmox hat. Auf der
[Seite mit den Releases](https://github.com/MarkusKeller8200/EduKSX-Suite/releases) liegt je eine Datei:

| Virtualisierung | Datei | Importieren |
|---|---|---|
| VMware | `….ova` | «OVF-Vorlage bereitstellen» |
| Hyper-V | `….vhdx.zip` | entpacken, neue VM der Generation 2 mit dieser Platte; Secure Boot auf «Microsoft UEFI-Zertifizierungsstelle» |
| Proxmox | `….qcow2` | leere VM anlegen, dann `qm importdisk <nummer> <datei> <speicher>`; Platte als SCSI anhängen |

Der VM 2 Prozessorkerne, 4 GB Arbeitsspeicher und genug Platz geben: Die Platte lässt sich vor dem Start vergrössern, Ubuntu nutzt
den Platz von selbst. Das Netz braucht DHCP, für eine feste Adresse am besten eine Reservation.

1. VM starten und die Konsole öffnen. Nach etwa einer Minute stehen dort eine Adresse, ein Einrichtungscode und ein Fingerabdruck.
2. Die Adresse im Browser öffnen. Der Browser warnt, weil das Zertifikat erst auf dieser VM entstanden ist: den Fingerabdruck mit der
   Konsole vergleichen, dann fortfahren.
3. Code eingeben und das Formular ausfüllen. Die Einrichtung dauert einige Minuten.
4. Am Schluss erscheinen das Wiederherstellungsblatt und das Einmalpasswort je Modul, **nur dieses eine Mal**. Ausdrucken, sicher
   ablegen und bestätigen. Danach schaltet sich die Einrichtung für immer aus.

Auf der Konsole meldest du dich als `eduksx` mit dem Passwort aus dem Formular an; alle Befehle unten gelten auch dort. SSH ist
ausgeschaltet, einschalten mit `sudo systemctl enable --now ssh`. Sicherheitsupdates von Ubuntu kommen von selbst, wenn nötig mit einem
Neustart um 4.30 Uhr. Ein NAS für die Sicherung bindest du nach der Einrichtung in `/etc/fstab` ein, trägst den Ordner in
`/opt/eduksx/.env` bei `EDUKSX_SICHERUNG` ein und startest `sudo eduksx start`.

### Auf einem eigenen Linux-Server

`install.sh` von der [Seite mit den Releases](https://github.com/MarkusKeller8200/EduKSX-Suite/releases) laden, ansehen und
starten:

```sh
less install.sh
sudo sh install.sh
```

Der Installer fragt Adresse, E-Mail, Module, Zertifikat, Ziel der Sicherung und Datenbank. Er prüft Prüfsumme und Signatur des Pakets,
erzeugt alle Schlüssel auf dem Server und startet die Module. Danach:

1. `sudo eduksx blatt` zeigt das Wiederherstellungsblatt. Ausdrucken und sicher ablegen: **Ohne den Schlüssel darauf lässt
   sich keine Sicherung zurückspielen.**
2. `sudo eduksx admin glossary` und `sudo eduksx admin registry` legen das erste Konto je Modul an. Das
   Einmalpasswort steht danach in `/opt/eduksx/einmalpasswort-<modul>.txt`, nur für root lesbar. Anmelden, Passwort ändern,
   Datei löschen.
3. In `/opt/eduksx/einstellungen/alle.env` den E-Mail-Versand eintragen, danach `sudo eduksx start` und `sudo eduksx mail-test`.

### Welche Datenbank?

| Wert | Wann |
|---|---|
| `sqlite` (Vorgabe) | eine Schule; keine weitere Pflege nötig |
| `postgres` | Schulgemeinde mit vielen gleichzeitigen Zugriffen oder besonders schützenswerte Personendaten (Registry) |

Die Wahl gilt für alle Module und lässt sich nach der Installation nicht umstellen. Sicherung, Updates und Wiederherstellung gehen mit
beiden gleich. PostgreSQL braucht etwas mehr Arbeitsspeicher.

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
EDUKSX_DATENBANK=sqlite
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
| `sudo eduksx mail-test` | Testmeldung an die verantwortliche Person |
| `sudo eduksx protokollpaket <modul>` | Protokolle für den Support, ohne Personendaten und verschlüsselt; braucht den Schlüssel des Supports in `einstellungen/<modul>.env` |

### Sicherung

Jede Nacht um 2 Uhr und vor jedem Update, verschlüsselt mit restic. Sicherungen der letzten 30 Tage bleiben erhalten. Am
Ersten des Monats wird die neueste Sicherung zur Probe zurückgeholt und geprüft.

Schlägt eine Sicherung, ihr Test oder ein Update fehl, geht eine E-Mail an die verantwortliche Person, höchstens eine je Vorgang und
Tag. Dafür muss der E-Mail-Versand eingetragen sein; sonst warnt die Seite «System».

### Updates

Korrekturen (zum Beispiel von 2026.11.0 auf 2026.11.1) kommen nachts um 3 Uhr automatisch. Neue Funktionen kommen nur, wenn du
sie startest: `sudo eduksx update 2027.2.0`. Startet eine neue Version nicht richtig, stellt die Suite die vorherige Version und
die Daten von vor dem Update wieder her. Automatische Updates ausschalten: `EDUKSX_UPDATES=aus` in `/opt/eduksx/.env`.

### Neuer Server

1. In die Antwortdatei zusätzlich `EDUKSX_SICHERUNG_SCHLUESSEL=<Schlüssel vom Wiederherstellungsblatt>` eintragen, Adresse,
   Module und Ziel der Sicherung wie bisher.
2. Installieren, danach `sudo eduksx wiederherstellen`.

Personendaten, die nach der gewählten Sicherung gelöscht wurden, löscht die Suite dabei erneut. Dafür führt sie ein eigenes
Löschregister und sichert es wenige Minuten nach jeder Löschung. Fehlt das passende Register, lehnt sie die Wiederherstellung ab.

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

## 7. Notfall

Zuerst nichts löschen und den Zeitpunkt aufschreiben. Die Befehle legen den bisherigen Stand unter `/opt/eduksx/notfall/` ab, statt ihn zu
löschen; dieser Ordner enthält Personendaten und gehört nach dem Notfall gelöscht. Sind Personendaten verloren oder in falsche Hände
geraten, die Meldepflicht prüfen.

| Was fehlt | Vorgehen |
|---|---|
| Löschregister beschädigt, seine Sicherung ist da (N1) | `sudo eduksx notfall register-holen <modul>` |
| Ein Schlüssel eines Moduls fehlt oder ist falsch (N2, N6) | `sudo eduksx notfall schluessel <modul> <schlüssel>`, Wert vom Wiederherstellungsblatt |
| Löschregister und seine Sicherung verloren, Daten in Ordnung (N3) | `sudo eduksx notfall register-neu <modul>`. Ältere Sicherungen sind danach gesperrt, weil sie Gelöschtes zurückbrächten. Blatt neu drucken |
| Daten und Sicherung verloren (N4) | `sudo eduksx notfall daten-neu <modul>`, danach `sudo eduksx admin <modul>` und Inhalte aus Exporten einlesen |
| Ganzer Server verloren | «Neuer Server» in Abschnitt 4 |
| Schlüssel der Sicherung und Wiederherstellungsblatt verloren | Die alten Sicherungen sind nicht mehr lesbar. Läuft der Server noch, sofort `sudo eduksx blatt` |

## 8. Ordner auf dem Server

Alles liegt in `/opt/eduksx`: `.env` (Einstellungen der Suite), `einstellungen/` (je Modul), `data/` (Daten), `secrets/`
(Schlüssel), `loeschregister/`, `versionen/` (laufende und vorherige Version), `status/` (Protokoll der Vorgänge).
