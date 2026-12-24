#!/bin/sh
# Läuft einmal beim Bau der VM-Vorlage (vm/eduksx.pkr.hcl) auf dem Ubuntu-Abbild.
set -eu
export DEBIAN_FRONTEND=noninteractive
quelle=/tmp/eduksx
cloud-init status --wait > /dev/null || true

apt-get update -q
apt-get dist-upgrade -qy
# Docker aus Ubuntu, damit es die automatischen Sicherheitsupdates bekommt; dazu die Dienste der drei Virtualisierungen
apt-get install -qy docker.io docker-compose-v2 cloud-guest-utils unattended-upgrades \
    qemu-guest-agent open-vm-tools linux-cloud-tools-virtual

install -d /opt/eduksx-vorlage
tar -xzf "$quelle"/eduksx-suite-*.tar.gz -C /opt/eduksx-vorlage
cp -R "$quelle/dist-vm" /opt/eduksx-vorlage/oberflaeche
cp "$quelle/einrichtung.py" /opt/eduksx-vorlage/
cp -R "$quelle/dateien/." /
chown -R root:root /opt/eduksx-vorlage /etc/systemd/system/eduksx-*.service /usr/local/sbin/eduksx-vorbereiten \
    /etc/netplan/60-eduksx.yaml /etc/apt/apt.conf.d/60eduksx
chmod -R u=rwX,go=rX /opt/eduksx-vorlage
chmod 755 /usr/local/sbin/eduksx-vorbereiten
chmod 600 /etc/netplan/60-eduksx.yaml
systemctl enable docker eduksx-vorbereiten eduksx-einrichtung

# Anmeldung nur an der Konsole; das Passwort setzt die Einrichtung. SSH schaltet die Schule bei Bedarf selbst ein
useradd --create-home --shell /bin/bash --groups sudo,adm eduksx
systemctl disable ssh.service ssh.socket
rm -f /etc/ssh/sshd_config.d/*cloud*

echo eduksx > /etc/hostname
sed -i '/^127\.0\.1\.1/d' /etc/hosts
echo "127.0.1.1 eduksx" >> /etc/hosts
ln -sf /usr/share/zoneinfo/Europe/Zurich /etc/localtime
echo Europe/Zurich > /etc/timezone

# cloud-init hat seine Arbeit getan. Eingeschaltet würde es auf fremden Plattformen Netz und Benutzer überschreiben
rm -f /etc/netplan/50-cloud-init.yaml
touch /etc/cloud/cloud-init.disabled

# Nichts Eindeutiges und nichts Überflüssiges in der Vorlage
apt-get autoremove -qy --purge
apt-get clean
rm -rf /var/lib/apt/lists/* /var/lib/cloud/instances /var/log/journal/* "$quelle"
find /var/log -type f -exec truncate -s 0 {} +
truncate -s 0 /etc/machine-id
rm -f /var/lib/dbus/machine-id /var/lib/systemd/random-seed
fstrim -a
