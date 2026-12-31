#!/usr/bin/env bash
# Run on the new Ubuntu Server:  sudo bash setup.sh
# Safe to run again: it rewrites the same settings and does not upgrade packages that are already installed.
set -euo pipefail
[ "$(id -u)" = 0 ] && [ -n "${SUDO_USER:-}" ] || { echo "Run as your user with: sudo bash setup.sh"; exit 1; }

# No updates unless you start them.
systemctl disable --now apt-daily.timer apt-daily-upgrade.timer
apt-get purge -y unattended-upgrades || true
printf 'APT::Periodic::Update-Package-Lists "0";\nAPT::Periodic::Unattended-Upgrade "0";\n' > /etc/apt/apt.conf.d/99-no-auto-updates
if command -v snap >/dev/null; then snap refresh --hold || true; fi

# Never sleeps; the power button does nothing.
systemctl mask sleep.target suspend.target hibernate.target hybrid-sleep.target
mkdir -p /etc/systemd/logind.conf.d
printf '[Login]\nHandlePowerKey=ignore\n' > /etc/systemd/logind.conf.d/no-power-key.conf

# Start once any one network port works, instead of waiting two minutes for the unplugged ones.
mkdir -p /etc/systemd/system/systemd-networkd-wait-online.service.d
printf '[Service]\nExecStart=\nExecStart=/usr/lib/systemd/systemd-networkd-wait-online --any --timeout=30\n' > /etc/systemd/system/systemd-networkd-wait-online.service.d/99-any-port.conf
systemctl daemon-reload

apt-get update
apt-get install -y --no-upgrade openssh-server docker.io docker-buildx git curl gzip gh rustup build-essential jq
systemctl enable --now ssh docker
usermod -aG docker "$SUDO_USER"
if getent group render >/dev/null; then usermod -aG render "$SUDO_USER"; fi

# Let your user's services run without anyone signed in.
loginctl enable-linger "$SUDO_USER"

echo
if command -v vgs >/dev/null && vgs --noheadings --units g --nosuffix -o vg_free 2>/dev/null | awk '$1 >= 1 { free = 1 } END { exit !free }'; then
  echo "Note: the disk has unused LVM space (see 'Grow the disk' in the README)."
fi
echo "Done. Now run:  sudo reboot"
