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

| Komponente                                                 | Verwendung                                                                 | Lizenz       | Vermarkten |
| ---------------------------------------------------------- | -------------------------------------------------------------------------- | ------------ | ---------- |
| [Caddy](https://github.com/caddyserver/caddy)              | Eingang der Suite: HTTPS, Startseite, Weiterleitung zu den Modulen (Image) | Apache-2.0   | ❔ offen   |
| [restic](https://github.com/restic/restic)                 | Verschlüsselte Sicherung (Image)                                           | BSD-2-Clause | ❔ offen   |
| [Docker CLI und Compose](https://github.com/docker/cli)    | Container «dienst»: Sicherung und Updates (Image)                          | Apache-2.0   | ❔ offen   |
| [cosign](https://github.com/sigstore/cosign)               | Signatur von Paket und Modul-Images prüfen (Image)                         | Apache-2.0   | ❔ offen   |
| [EduKSX-UI](https://github.com/MarkusKeller8200/EduKSX-UI) | Farben und Logos der Startseite (kopiert)                                  | MIT          | ❔ offen   |

**Noch zu klären (Vermarkten):** Caddy, restic, Docker CLI und Compose, cosign, EduKSX-UI

<!-- /third-party:liste -->
