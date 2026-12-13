# fail2ban-bitrixvm-centos9

Готовый установочный пакет расширения Fail2Ban для защиты коробочной версии Битрикс24 на CentOS 9 / BitrixVM.

Пакет предназначен для типовой схемы BitrixVM:

```text
Интернет → nginx → Apache/PHP → Битрикс24
```

Основная задача — закрыть наиболее частые классы атак и сканирования, не ломая штатные URL Битрикс24, REST-интеграции и административные разделы.

## Назначение

Пакет включает конфигурацию Fail2Ban для:

- блокировки массового сканирования `.env`, `.git`, `.aws`, `.ssh`, конфигурационных файлов и служебных endpoints;
- блокировки подозрительных User-Agent сканеров и badbots;
- блокировки повторных ошибок входа по событиям безопасности Битрикс24;
- исключения успешного обратного вызова VibeOffice из `nginx-badbots`;
- блокировки повторных нарушителей через `recidive`;
- интеграции с `firewalld` через rich rules;
- сохранения дефолтного `/etc/fail2ban/jail.conf` без изменений.

## Поддерживаемое окружение

Пакет рассчитан на:

- CentOS Stream 9 / AlmaLinux 9 / Rocky Linux 9;
- BitrixVM;
- Битрикс24 коробочная версия;
- nginx на фронте;
- Apache/PHP на backend;
- firewalld;
- Fail2Ban 1.1.0 в рабочей установке;
- журнал systemd для SSH и rsyslog с событиями безопасности Битрикс24
  в `/var/log/messages` для `bitrix-auth-post`;
- `/var/log/fail2ban.log` для `recidive`.

Перед установкой убедитесь, что события входа поступают в системный журнал
в формате, который ожидает [фильтр](files/filter.d/bitrix-auth-post.conf).
Скрипт не настраивает экспорт этих событий. Для уведомлений через
`action_mwl` проверьте наличие sendmail и whois и задайте локальные
значения `sender` и `destemail`. Адреса в пакете служат примером.

## Что устанавливается

```text
/etc/fail2ban/jail.d/00-firewalld.conf
/etc/fail2ban/jail.d/10-default.local
/etc/fail2ban/jail.d/20-bitrixvm.local
/etc/fail2ban/jail.d/99-revoltage-vibeoffice-webhook.local

/etc/fail2ban/filter.d/nginx-badbots.conf
/etc/fail2ban/filter.d/nginx-badbots.local
/etc/fail2ban/filter.d/nginx-bad-scan.conf
/etc/fail2ban/filter.d/nginx-bad-scan.local
/etc/fail2ban/filter.d/bitrix-auth-post.conf
/etc/fail2ban/filter.d/permanent-ban.conf
```

Файл `/etc/fail2ban/jail.conf` пакет не изменяет. При обновлении передайте
текущий список доверенных адресов через `--ignore-ip`. Установщик заменит
перечисленные файлы и сохранит исходные в
`/etc/fail2ban/backup-bitrixvm-*`. Проверьте прежние локальные переопределения
и почтовые адреса перед применением. Установщик проверяет конфигурацию
после замены файлов, пытается включить firewalld и перезапускает Fail2Ban.
При ошибке файлы из резервной копии нужно вернуть вручную.

## Активные jail после установки

```text
sshd
nginx-badbots
nginx-bad-scan
bitrix-auth-post
recidive
```

Подготовлены, но выключены по умолчанию:

```text
nginx-limit-req
permanent-ban
```

## Быстрая установка

```bash
tar -xzf fail2ban-bitrixvm-centos9.tar.gz
cd fail2ban-bitrixvm-centos9

sudo bash ./install.sh \
  --ssh-port 3350 \
  --ignore-ip "127.0.0.1/8 ::1"
```

Если Fail2Ban или firewalld ещё не установлены:

```bash
sudo bash ./install.sh \
  --install-packages \
  --ssh-port 3350 \
  --ignore-ip "127.0.0.1/8 ::1"
```

## Параметры install.sh

```text
--install-packages       установить fail2ban/firewalld через dnf
--ssh-port PORT          SSH-порт для jail sshd, по умолчанию 3350
--ignore-ip "LIST"       список доверенных IP/CIDR через пробел
-h, --help               справка
```

## Проверка после установки

```bash
sudo fail2ban-client status
```

Ожидаемый набор jail:

```text
bitrix-auth-post, nginx-bad-scan, nginx-badbots, recidive, sshd
```

Проверка конкретного jail:

```bash
sudo fail2ban-client status nginx-bad-scan
sudo fail2ban-client status nginx-badbots
sudo fail2ban-client status bitrix-auth-post
sudo fail2ban-client status sshd
sudo fail2ban-client status recidive
```

## Валидация конфигурации

```bash
sudo bash ./scripts/validate.sh
```

Скрипт показывает итоговые счётчики для журналов nginx и
`/var/log/messages`. Проверить параметры загруженных jail вручную можно
следующими командами.

```bash
sudo fail2ban-client -t

sudo fail2ban-client get nginx-badbots ignoreregex
sudo fail2ban-client status bitrix-auth-post
sudo fail2ban-client get bitrix-auth-post logpath
sudo fail2ban-client get nginx-bad-scan failregex
```

## Исключение для VibeOffice

В `nginx-badbots` сохраняется блокировка `Go-http-client/1.1`.
[Исключение](files/jail.d/99-revoltage-vibeoffice-webhook.local) учитывает
формат строки access log BitrixVM, код ответа 200, метод POST, HTTP/1.1,
точный User-Agent и путь
`/bitrix/services/main/ajax.php?action=disk.api.vibeoffice.webhook`.
Оно действует только в этом jail и не требует списка IP.
Совпадение строки с шаблоном не подтверждает личность отправителя.

## Что ловит nginx-bad-scan

Фильтр `nginx-bad-scan` предназначен для жёсткого бана с первой попытки по очевидно вредоносным URI.

Покрываются:

- `.env`, `.env.*`;
- `.git`, `.git/config`;
- `.aws/credentials`, `.aws/config`;
- `.ssh/id_rsa`, `.ssh/id_ed25519`, `authorized_keys`;
- `phpinfo`, `wp-config.php`, `adminer`, `phpmyadmin`;
- Spring Actuator: `actuator/env`, `heapdump`, `configprops`, `threaddump`;
- Docker/Kubernetes/Terraform/Helm/Serverless конфиги;
- `WEB-INF`, `META-INF`;
- `.idea`, `.vscode`;
- `application.yml`, `application.properties`, `appsettings.*.json`;
- `serviceaccount.json`, `gcp.json`, `aws_credentials.json`;
- кодированные последовательности обхода каталогов;
- `cgi-bin` exploit probes;
- WordPress exploit probes;
- OWA, Geoserver и обращения к служебным адресам PHP и систем мониторинга.

Фильтр специально не использует широкие правила вида:

```text
/rest/*
/api/*
/admin/*
/settings/*
/config/*
```

Потому что в Битрикс24 такие пути и слова встречаются в штатных URL, REST и frontend-assets.

## Что ловит bitrix-auth-post

Jail читает новые записи `/var/log/messages` с момента запуска.
[Фильтр](files/filter.d/bitrix-auth-post.conf) находит ошибки
`USER_LOGIN` и `USER_LOGIN_NOT_FOUND` модуля `main` с сообщением
о неправильном логине или пароле на русском или английском языке.
IP берётся из поля `remoteAddr`. Обычные POST-запросы к форме входа
не влияют на счётчик. Порог составляет 10 ошибок за 5 минут,
срок блокировки — 12 часов.

## Что ловит bitrix-rest-abuse

В репозитории сохранён [дополнительный фильтр](files/filter.d/bitrix-rest-abuse.conf)
для Bitrix24 REST API. Установщик его не копирует и не включает этот jail.

Покрываются частые запросы вида:

```text
POST /rest/app.info.json
POST /rest/user.current.json
POST /rest/profile.json
POST /rest/batch.json
```

от клиентов:

```text
Python/aiohttp
python-requests
curl
wget
Go-http-client
```

Фильтр намеренно не банит все `/rest/*`, потому что REST API может использоваться штатными интеграциями.

## nginx-защита от неправильного HTTP_HOST

Если Битрикс24 фиксирует события `SECURITY_HOST_RESTRICTION / HTTP_HOST`, значит часть мусорного трафика доходит до PHP/Bitrix.

Для такого случая в пакете есть пример:

```text
files/nginx/00_invalid_host.conf.example
```

Он реализует схему:

```text
неизвестный Host → nginx default_server → return 444
валидный домен   → рабочий server block Битрикс24
```

Пример включения в BitrixVM:

```bash
sudo cp files/nginx/00_invalid_host.conf.example /etc/nginx/bx/site_avaliable/00_invalid_host.conf
sudo ln -s /etc/nginx/bx/site_avaliable/00_invalid_host.conf /etc/nginx/bx/site_enabled/00_invalid_host.conf
sudo nginx -t
sudo systemctl reload nginx
```

Перед включением необходимо убрать `default_server` с рабочего server block домена Битрикс24.

Целевая схема:

```text
listen 80 default_server;       server_name _;               return 444;
listen 443 default_server ssl;  server_name _;               return 444;

listen 80;                      server_name crm.example.ru;  Bitrix24;
listen 443 ssl;                 server_name crm.example.ru;  Bitrix24;
```

## Проверка nginx HTTP_HOST guard

Корректный домен:

```bash
curl -I http://crm.example.ru/
curl -k -I https://crm.example.ru/
```

Ожидаемо: `301`, `302` или `200`.

Мусорный Host:

```bash
curl -v http://SERVER_IP/ -H 'Host: bad.example'
curl -k -v https://SERVER_IP/ -H 'Host: bad.example'
```

Ожидаемо: `Empty reply from server` или для HTTPS/HTTP2 `HTTP/2 stream 0 was not closed cleanly: PROTOCOL_ERROR`.

Это нормальное поведение для `return 444`.

## Удаление

```bash
sudo bash ./uninstall.sh
```

Проверьте резервную копию перед удалением. Скрипт сохраняет текущие файлы
в `/etc/fail2ban/backup-before-uninstall-bitrixvm-*`, проверяет конфигурацию
после удаления и перезапускает Fail2Ban. Файл `00-firewalld.conf` остаётся.

Для `nginx-badbots.conf`, `nginx-bad-scan.local` и правила VibeOffice
установщик сохраняет исходное состояние в `/etc/fail2ban/bitrixvm-original`.
Не удаляйте этот каталог. При повторной установке сохраняется первая копия.
При удалении используйте ту же ревизию пакета. Если эти файлы изменились,
скрипт остановится до удаления. Без записи об установке он их пропустит.
Остальные файлы при необходимости восстанавливаются вручную из копии.

## Структура репозитория

```text
fail2ban-bitrixvm-centos9/
├── README.md
├── LICENSE
├── CHANGELOG.md
├── VERSION
├── install.sh
├── uninstall.sh
├── scripts/
│   └── validate.sh
├── files/
│   ├── jail.d/
│   │   ├── 00-firewalld.conf
│   │   ├── 10-default.local
│   │   ├── 20-bitrixvm.local
│   │   └── 99-revoltage-vibeoffice-webhook.local
│   ├── filter.d/
│   │   ├── nginx-badbots.conf
│   │   ├── nginx-badbots.local
│   │   ├── nginx-bad-scan.conf
│   │   ├── nginx-bad-scan.local
│   │   ├── bitrix-auth-post.conf
│   │   ├── bitrix-rest-abuse.conf
│   │   └── permanent-ban.conf
│   └── nginx/
│       └── 00_invalid_host.conf.example
└── docs/
    └── SECURITY_EVENT_LOG_ANALYSIS.md
```

## Рекомендации по эксплуатации

1. Не включайте жёсткий ban на весь `/rest/*`.
2. Не включайте жёсткий ban на все `/api/*`, `/admin/*`, `/settings/*`, `/config/*`.
3. Apache-jails не включаются по умолчанию, потому что в схеме nginx → Apache backend может видеть `127.0.0.1`, а не реальный внешний IP.
4. `permanent-ban` выключен по умолчанию. Его нужно включать только после настройки отдельного механизма записи в `/var/log/fail2ban-permanent-ban.log`.
5. Перед production-включением всегда прогоняйте `fail2ban-regex` по реальным nginx access logs.
6. Для сетевых CIDR-блокировок используйте firewalld rich rules напрямую.

## Лицензия

MIT.
