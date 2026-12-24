# Lizenzen

Eigene Einschätzungen (Rechte am Code, Dienste, Vorlagen) gehören hierher; beim Neuerzeugen ersetzt `third_party.py --lizenzen` nur den markierten Block unten.

## Komponenten und Lizenzen

<!-- third-party:liste -->

Erzeugt aus `docs/third-party.json` mit `python3 .github/blueprint/third_party.py --lizenzen`. Die Spalte «Vermarkten» sagt, ob ein vermarktetes bzw. kostenpflichtiges Angebot die Komponente so einsetzen darf.

### Dieses Projekt

| Komponente                                                       | Verwendung     | Lizenz            | Vermarkten |
| ---------------------------------------------------------------- | -------------- | ----------------- | ---------- |
| [EduKSX-Suite](https://github.com/MarkusKeller8200/eduksx-suite) | Dieses Projekt | AGPL-3.0-or-later | ❔ offen   |

### Im Programm bzw. auf dem Server enthalten

| Komponente                                                                 | Verwendung                                                                 | Lizenz                  | Vermarkten |
| -------------------------------------------------------------------------- | -------------------------------------------------------------------------- | ----------------------- | ---------- |
| [Caddy](https://github.com/caddyserver/caddy)                              | Eingang der Suite: HTTPS, Startseite, Weiterleitung zu den Modulen (Image) | Apache-2.0              | ❔ offen   |
| [PostgreSQL](https://github.com/postgres/postgres)                         | Datenbank der Module, zur Wahl beim Installieren (Image)                   | PostgreSQL              | ❔ offen   |
| [Ubuntu Server LTS](https://ubuntu.com/legal/intellectual-property-policy) | Betriebssystem der VM-Vorlage, mit Docker aus Ubuntu                       | Verschiedene (je Paket) | ❔ offen   |
| [restic](https://github.com/restic/restic)                                 | Verschlüsselte Sicherung (Image)                                           | BSD-2-Clause            | ❔ offen   |
| [Docker CLI und Compose](https://github.com/docker/cli)                    | Container «dienst»: Sicherung und Updates (Image)                          | Apache-2.0              | ❔ offen   |
| [cosign](https://github.com/sigstore/cosign)                               | Signatur von Paket und Modul-Images prüfen (Image)                         | Apache-2.0              | ❔ offen   |
| [EduKSX-UI](https://github.com/MarkusKeller8200/EduKSX-UI)                 | Bausteine, Farben und Logos von Startseite und «System»                    | MIT                     | ❔ offen   |
| [React](https://github.com/facebook/react)                                 | Startseite und «System»                                                    | MIT                     | ❔ offen   |
| [Lucide](https://github.com/lucide-icons/lucide)                           | Symbole (über EduKSX-UI)                                                   | ISC                     | ❔ offen   |
| [Inter (Fontsource)](https://github.com/rsms/inter)                        | Schrift, mit der Suite ausgeliefert                                        | OFL-1.1                 | ❔ offen   |

### Bau, Tests und Entwicklung (nicht ausgeliefert)

| Komponente                                                                | Verwendung                             | Lizenz       | Vermarkten |
| ------------------------------------------------------------------------- | -------------------------------------- | ------------ | ---------- |
| [Vite](https://github.com/vitejs/vite)                                    | Bau der Startseite                     | MIT          | ❔ offen   |
| [Tailwind CSS](https://github.com/tailwindlabs/tailwindcss)               | Bau der Startseite                     | MIT          | ❔ offen   |
| [TypeScript](https://github.com/microsoft/TypeScript)                     | Typprüfung der Startseite              | Apache-2.0   | ❔ offen   |
| [Packer](https://github.com/hashicorp/packer)                             | VM-Vorlage bauen (nicht ausgeliefert)  | BUSL-1.1     | ❔ offen   |
| [Packer-Plugin für QEMU](https://github.com/hashicorp/packer-plugin-qemu) | VM-Vorlage bauen                       | MPL-2.0      | ❔ offen   |
| [QEMU](https://github.com/qemu/qemu)                                      | VM-Vorlage bauen, umwandeln und testen | GPL-2.0-only | ❔ offen   |

**Noch zu klären (Vermarkten):** Caddy, PostgreSQL, Ubuntu Server LTS, restic, Docker CLI und Compose, cosign, EduKSX-UI, React, Lucide, Inter (Fontsource), Vite, Tailwind CSS, TypeScript, Packer, Packer-Plugin für QEMU, QEMU

<!-- /third-party:liste -->
