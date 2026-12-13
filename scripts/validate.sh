#!/usr/bin/env bash
set -euo pipefail

echo "== проверка конфигурации fail2ban =="
sudo fail2ban-client -t
sudo fail2ban-client status

echo "== исключения nginx-badbots для VibeOffice =="
sudo fail2ban-client get nginx-badbots ignoreregex

# Выводим только статистику, без отдельных событий и содержимого запросов.
summarize_log() {
  sudo fail2ban-regex --print-no-missed --print-no-ignored "$1" "$2" |
    awk '/^Lines: [0-9]+ lines?,/ { print; found = 1 } END { if (!found) exit 1 }'
}

echo "== совпадения nginx-bad-scan =="
if (( $# == 0 )); then
  set -- /var/log/nginx/*access*.log
fi
for access_log in "$@"; do
  echo "$access_log"
  summarize_log "$access_log" nginx-bad-scan
done

echo "== ошибки входа bitrix-auth-post =="
summarize_log /var/log/messages bitrix-auth-post
