#!/bin/bash
# CachyOS updates
# Should be run as root user from script in /root/bin
set -e
set -o pipefail

CURL="curl -fsS -m 10 --retry 5 -o /dev/null"
UPDATE_URL=""
KOPIA_URL=""

until host google.com &>/dev/null; do
  echo "Waiting for DNS..."
  sleep 2
done

LOGFILE="$HOME/bin/updates.log"
rm -f $LOGFILE

if kopia repository status >/dev/null; then
  echo "Running kopia"
  until kopia snapshot create /home --no-progress 2>&1 | tee -a $LOGFILE; do
    echo "Kopia failed. Waiting."
    sleep 30
  done
  if [ -n "$KOPIA_URL" ]; then
    $CURL $KOPIA_URL
  fi
fi

if command -v flatpak >/dev/null; then
  flatpak update --noninteractive -y 2>&1 | tee -a $LOGFILE
fi
cachyos-rate-mirrors
pacman -Syu --noconfirm --noprogressbar 2>&1 | tee -a $LOGFILE
# Remove orphans
if orphans=$(pacman -Qdtq); then
  if [ -n "$orphans" ]; then
    pacman -Rns --noconfirm $orphans 2>&1 | tee -a $LOGFILE
  fi
fi
# Cleanup cache
(
  set +o pipefail
  yes | pacman -Scc 2>&1 | tee -a $LOGFILE
)
rm -rf /var/cache/pacman/pkg/download-*

if [ -n "$UPDATE_URL" ]; then
  $CURL $UPDATE_URL
fi
if grep -q "upgrading" $LOGFILE; then
  echo "Rebooting due to package updates"
  reboot
  exit 0
fi

echo "No reboot necessary"
exit 0
