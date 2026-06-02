#!/usr/bin/env bash
set -euo pipefail

if [[ "${EUID}" -ne 0 ]]; then
  echo "ERROR: запустите от root или через sudo" >&2
  exit 1
fi

FILES=(
  /etc/fail2ban/jail.d/10-default.local
  /etc/fail2ban/jail.d/20-bitrixvm.local
  /etc/fail2ban/filter.d/nginx-badbots.local
  /etc/fail2ban/filter.d/nginx-bad-scan.conf
  /etc/fail2ban/filter.d/bitrix-auth-post.conf
  /etc/fail2ban/filter.d/bitrix-rest-abuse.conf
  /etc/fail2ban/filter.d/permanent-ban.conf
)

BACKUP_DIR="/etc/fail2ban/backup-before-uninstall-bitrixvm-$(date +%F_%H-%M-%S)"
mkdir -p "${BACKUP_DIR}"

for file in "${FILES[@]}"; do
  if [[ -e "$file" || -L "$file" ]]; then
    mkdir -p "${BACKUP_DIR}/$(dirname "${file#/etc/fail2ban/}")"
    cp -a "$file" "${BACKUP_DIR}/${file#/etc/fail2ban/}"
    rm -f "$file"
  fi
done

fail2ban-client -t
systemctl restart fail2ban

echo "OK: конфигурация Fail2Ban для BitrixVM удалена."
echo "Backup: ${BACKUP_DIR}"
fail2ban-client status
