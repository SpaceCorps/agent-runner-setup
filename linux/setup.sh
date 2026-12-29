#!/usr/bin/env bash
# Run once on the new Ubuntu Server:  sudo bash setup.sh
set -euo pipefail
[ "$(id -u)" = 0 ] && [ -n "${SUDO_USER:-}" ] || { echo "Run as your user with: sudo bash setup.sh"; exit 1; }
. /etc/os-release

# No updates unless you start them.
systemctl disable --now apt-daily.timer apt-daily-upgrade.timer
apt-get purge -y unattended-upgrades || true
printf 'APT::Periodic::Update-Package-Lists "0";\nAPT::Periodic::Unattended-Upgrade "0";\n' > /etc/apt/apt.conf.d/99-no-auto-updates
if command -v snap >/dev/null; then snap refresh --hold || true; fi

# Never sleeps; the power button does nothing.
systemctl mask sleep.target suspend.target hibernate.target hybrid-sleep.target
mkdir -p /etc/systemd/logind.conf.d
printf '[Login]\nHandlePowerKey=ignore\n' > /etc/systemd/logind.conf.d/no-power-key.conf

apt-get update
apt-get install -y openssh-server docker.io docker-buildx git curl gh rustup build-essential
systemctl enable --now ssh docker
usermod -aG docker "$SUDO_USER"

# Tailscale, from its own repository.
curl -fsSL "https://pkgs.tailscale.com/stable/ubuntu/$VERSION_CODENAME.noarmor.gpg" -o /usr/share/keyrings/tailscale-archive-keyring.gpg
curl -fsSL "https://pkgs.tailscale.com/stable/ubuntu/$VERSION_CODENAME.tailscale-keyring.list" -o /etc/apt/sources.list.d/tailscale.list
apt-get update
apt-get install -y tailscale

# Let your user's services run without anyone signed in.
loginctl enable-linger "$SUDO_USER"

echo
echo "Done. Now run:  sudo reboot"
echo "Then:           sudo tailscale up"
