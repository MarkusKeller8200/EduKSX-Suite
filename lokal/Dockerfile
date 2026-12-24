# Testanwendung auf dem eigenen Rechner: baut das Paket aus dem ausgecheckten Stand und installiert es mit dem echten
# Installer. Braucht auf dem Rechner nur Docker, weder Python noch Node noch Git Bash. Aufruf: lokal-testen.bat bzw. .sh
FROM node:24-alpine AS oberflaeche
WORKDIR /bau/oberflaeche
COPY oberflaeche/package.json oberflaeche/package-lock.json ./
RUN npm ci --no-audit --no-fund
COPY oberflaeche ./
RUN npm run build

FROM python:3.14-alpine AS paket
WORKDIR /bau
COPY . .
COPY --from=oberflaeche /bau/oberflaeche/dist oberflaeche/dist
RUN python werkzeuge/bauen.py

FROM docker:29-cli
COPY --from=paket /bau/dist /paket
COPY lokal/lokal.sh /usr/local/bin/lokal
ENTRYPOINT ["sh", "/usr/local/bin/lokal"]
