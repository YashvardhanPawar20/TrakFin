#!/usr/bin/env bash
# Prepares a fresh Ubuntu server. Safe to run again.
# Usage: sudo bash server-setup.sh
set -euo pipefail

export DEBIAN_FRONTEND=noninteractive
apt-get update -q
apt-get install -yq docker.io docker-compose-v2 docker-buildx git unattended-upgrades netfilter-persistent iptables-persistent

# Oracle's Ubuntu images refuse everything except SSH. Must come before that rule.
for port in 80 443; do
  iptables -C INPUT -p tcp --dport $port -j ACCEPT 2>/dev/null ||
    iptables -I INPUT 1 -p tcp --dport $port -j ACCEPT
done
# Only our two rules are added to the saved file: a full save would also
# freeze Docker's own rules.
rules=/etc/iptables/rules.v4
for port in 80 443; do
  if [ -f $rules ] && ! grep -q -- "--dport $port -j ACCEPT" $rules; then
    sed -i "0,/^-A INPUT/s//-A INPUT -p tcp --dport $port -j ACCEPT\n-A INPUT/" $rules
  fi
done

# Building the image needs more memory than a small server has.
if [ ! -f /swapfile ]; then
  fallocate -l 2G /swapfile && chmod 600 /swapfile && mkswap /swapfile && swapon /swapfile
  echo '/swapfile none swap sw 0 0' >> /etc/fstab
fi

install -d -m 700 /etc/trakfin /var/backups/trakfin
systemctl enable --now docker

cat > /etc/cron.d/trakfin <<'CRON'
PATH=/usr/sbin:/usr/bin:/sbin:/bin
30 21 * * * root /opt/trakfin/deploy/backup.sh 2>&1 | logger -t trakfin-backup
CRON
echo "Server ready"
