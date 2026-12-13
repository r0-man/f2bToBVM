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
  /etc/fail2ban/filter.d/permanent-ban.conf
)

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
STATE_DIR=/etc/fail2ban/bitrixvm-original
for rel in jail.d/99-revoltage-vibeoffice-webhook.local \
           filter.d/nginx-badbots.conf \
           filter.d/nginx-bad-scan.local; do
  original="$STATE_DIR/$rel"
  target="/etc/fail2ban/$rel"
  if [[ ! -f "$original" && ! -f "$original.absent" ]]; then
    continue
  fi
  if [[ -L "$target" || ( -e "$target" && ! -f "$target" ) ]]; then
    echo "ERROR: expected a regular file: $target" >&2
    exit 1
  fi
  if [[ -f "$target" ]] && ! cmp -s -- "$target" "$PROJECT_DIR/files/$rel"; then
    echo "ERROR: local changes, check before removing: $target" >&2
    exit 1
  fi
  FILES+=("$target")
done

BACKUP_DIR="/etc/fail2ban/backup-before-uninstall-bitrixvm-$(date +%F_%H-%M-%S)"
mkdir -p "${BACKUP_DIR}"

for file in "${FILES[@]}"; do
  if [[ -e "$file" || -L "$file" ]]; then
    mkdir -p "${BACKUP_DIR}/$(dirname "${file#/etc/fail2ban/}")"
    cp -a "$file" "${BACKUP_DIR}/${file#/etc/fail2ban/}"
    rm -f "$file"
  fi
  original="$STATE_DIR/${file#/etc/fail2ban/}"
  if [[ -f "$original" ]]; then
    mv -- "$original" "$file"
  elif [[ -f "$original.absent" ]]; then
    rm -f -- "$original.absent"
  fi
done

fail2ban-client -t
systemctl restart fail2ban

echo "OK: конфигурация Fail2Ban для BitrixVM удалена."
echo "Backup: ${BACKUP_DIR}"
fail2ban-client status
