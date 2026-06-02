# CHANGELOG

## v1.0.0

- Добавлена установка через `install.sh`.
- Добавлено удаление через `uninstall.sh`.
- Добавлена проверка через `scripts/validate.sh`.
- Добавлен BitrixVM-safe фильтр `nginx-bad-scan`.
- Добавлена rate-based защита авторизации `bitrix-auth-post`.
- Добавлена защита от подозрительной автоматизации REST API `bitrix-rest-abuse`.
- Добавлен пример nginx `default_server` для отсечения неправильного `HTTP_HOST`.
- Добавлена поддержка CentOS 9 / firewalld rich rules.
- Основной `/etc/fail2ban/jail.conf` не изменяется.
