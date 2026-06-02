#!/usr/bin/env bash
set -euo pipefail

ACCESS_LOG="${1:-/var/log/nginx/*access*.log}"

echo "== проверка конфигурации fail2ban =="
sudo fail2ban-client -t

echo
echo "== активные jail =="
sudo fail2ban-client status

echo
echo "== совпадения nginx-bad-scan =="
sudo fail2ban-regex ${ACCESS_LOG} /etc/fail2ban/filter.d/nginx-bad-scan.conf --print-all-matched || true

echo
echo "== совпадения bitrix-auth-post =="
sudo fail2ban-regex ${ACCESS_LOG} /etc/fail2ban/filter.d/bitrix-auth-post.conf --print-all-matched || true

echo
echo "== совпадения bitrix-rest-abuse =="
sudo fail2ban-regex ${ACCESS_LOG} /etc/fail2ban/filter.d/bitrix-rest-abuse.conf --print-all-matched || true
