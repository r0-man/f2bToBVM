#!/usr/bin/env bash
set -euo pipefail

PROJECT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
INSTALL_PACKAGES=0
SSH_PORT="3350"
IGNORE_IP="127.0.0.1/8 ::1"

usage() {
  cat <<'EOF'
Использование:
  sudo ./install.sh [options]

Параметры:
  --install-packages       установить fail2ban/firewalld через dnf
  --ssh-port PORT          SSH-порт для jail sshd, по умолчанию 3350
  --ignore-ip "LIST"       список доверенных IP/CIDR через пробел
  -h, --help               показать справку
EOF
}

while [[ $# -gt 0 ]]; do
  case "$1" in
    --install-packages) INSTALL_PACKAGES=1; shift ;;
    --ssh-port) SSH_PORT="${2:?missing ssh port}"; shift 2 ;;
    --ignore-ip) IGNORE_IP="${2:?missing ignore-ip list}"; shift 2 ;;
    -h|--help) usage; exit 0 ;;
    *) echo "ERROR: неизвестный аргумент: $1" >&2; usage; exit 1 ;;
  esac
done

if [[ "${EUID}" -ne 0 ]]; then
  echo "ERROR: запустите от root или через sudo" >&2
  exit 1
fi

if [[ "${INSTALL_PACKAGES}" -eq 1 ]]; then
  dnf install -y epel-release || true
  dnf install -y fail2ban fail2ban-firewalld firewalld
fi

command -v fail2ban-client >/dev/null 2>&1 || { echo "ERROR: fail2ban-client not found" >&2; exit 1; }
command -v systemctl >/dev/null 2>&1 || { echo "ERROR: systemctl not found" >&2; exit 1; }

if [[ ! -d /etc/fail2ban ]]; then
  echo "ERROR: /etc/fail2ban not found" >&2
  exit 1
fi

percent_check_file() {
  local file="$1"
  if grep -vE '^[[:space:]]*(#|$)' "$file" | grep -nP '(?<!%)%(?![%\(])' >/tmp/f2b_percent_check.$$ 2>/dev/null; then
    echo "ERROR: single percent sign found in active config lines: $file" >&2
    cat /tmp/f2b_percent_check.$$ >&2
    rm -f /tmp/f2b_percent_check.$$
    exit 1
  fi
  rm -f /tmp/f2b_percent_check.$$
}
percent_check_file "${PROJECT_DIR}/files/filter.d/nginx-bad-scan.conf"

BACKUP_DIR="/etc/fail2ban/backup-bitrixvm-$(date +%F_%H-%M-%S)"
mkdir -p "${BACKUP_DIR}"

backup_if_exists() {
  local target="$1"
  if [[ -e "${target}" || -L "${target}" ]]; then
    mkdir -p "${BACKUP_DIR}/$(dirname "${target#/etc/fail2ban/}")"
    cp -a "${target}" "${BACKUP_DIR}/${target#/etc/fail2ban/}"
  fi
}

install_file() {
  local src="$1"
  local dst="$2"
  backup_if_exists "$dst"
  install -D -m 0644 "$src" "$dst"
}

install_file "${PROJECT_DIR}/files/jail.d/00-firewalld.conf" /etc/fail2ban/jail.d/00-firewalld.conf
install_file "${PROJECT_DIR}/files/jail.d/10-default.local" /etc/fail2ban/jail.d/10-default.local
install_file "${PROJECT_DIR}/files/jail.d/20-bitrixvm.local" /etc/fail2ban/jail.d/20-bitrixvm.local
install_file "${PROJECT_DIR}/files/filter.d/nginx-badbots.local" /etc/fail2ban/filter.d/nginx-badbots.local
install_file "${PROJECT_DIR}/files/filter.d/nginx-bad-scan.conf" /etc/fail2ban/filter.d/nginx-bad-scan.conf
install_file "${PROJECT_DIR}/files/filter.d/bitrix-auth-post.conf" /etc/fail2ban/filter.d/bitrix-auth-post.conf
install_file "${PROJECT_DIR}/files/filter.d/bitrix-rest-abuse.conf" /etc/fail2ban/filter.d/bitrix-rest-abuse.conf
install_file "${PROJECT_DIR}/files/filter.d/permanent-ban.conf" /etc/fail2ban/filter.d/permanent-ban.conf

sed -i "s|^ignoreip = .*|ignoreip = ${IGNORE_IP}|" /etc/fail2ban/jail.d/10-default.local
sed -i "s|^port = __SSH_PORT__|port = ${SSH_PORT}|" /etc/fail2ban/jail.d/20-bitrixvm.local

fail2ban-client -t

systemctl enable --now firewalld >/dev/null 2>&1 || true
systemctl enable --now fail2ban
systemctl restart fail2ban

echo "OK: конфигурация Fail2Ban для BitrixVM установлена."
echo "Backup: ${BACKUP_DIR}"
fail2ban-client status
