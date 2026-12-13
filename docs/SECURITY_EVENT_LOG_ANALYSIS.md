# Анализ событий безопасности Битрикс24

Этот документ фиксирует классы событий, под которые расширялась конфигурация Fail2Ban.

## SECURITY_HOST_RESTRICTION / HTTP_HOST

Если Битрикс24 фиксирует большое количество событий `SECURITY_HOST_RESTRICTION / HTTP_HOST`, это означает, что запросы с некорректным HTTP Host доходят до PHP/Bitrix.

Fail2Ban может заблокировать часть источников после анализа access log, но правильный первый уровень защиты — nginx `default_server` с `return 444`.

Рекомендуемая схема:

```text
unknown Host → nginx default_server → return 444
valid Host   → рабочий server block Битрикс24
```

## Массовый secret/config scan

Типовые URI:

```text
/.env
/.git/config
/.aws/credentials
/.ssh/id_rsa
/config.json
/secrets.yml
/application.yml
/appsettings.Production.json
/serviceaccount.json
/gcp.json
/aws_credentials.json
```

Такие запросы считаются явным сканированием и блокируются `nginx-bad-scan` с `maxretry = 1`.

## Spring Actuator probes

Типовые URI:

```text
/actuator/env
/api/actuator/env
/heapdump
/configprops
/threaddump
/logfile
/metrics
```

Покрываются `nginx-bad-scan`.

## Docker / Kubernetes / Terraform / Helm

Типовые URI:

```text
/docker-compose.yml
/terraform.tfstate
/terraform.tfvars
/helm/values.yaml
/helm/secrets.yaml
/kubernetes/secrets.yaml
```

Покрываются `nginx-bad-scan`.

## IDE / Java / application metadata

Типовые URI:

```text
/.idea/dataSources.xml
/.vscode/settings.json
/WEB-INF/web.xml
/META-INF/MANIFEST.MF
/application.properties
/application.yml
```

Покрываются `nginx-bad-scan`.

## Bitrix24 REST automation probes

Пример подозрительного паттерна:

```text
POST /rest/app.info.json
User-Agent: Python/... aiohttp/...
```

Такой трафик не является обычным web-scan. Он может означать:

- проверку доступности REST API;
- проверку валидности webhook/OAuth-контекста;
- автоматизированную инвентаризацию портала;
- легитимную интеграцию.

В репозитории есть дополнительный фильтр `bitrix-rest-abuse`. По умолчанию он не устанавливается, соответствующий jail отключён.

## Почему не банится весь /rest/*

В Битрикс24 REST используется штатными интеграциями. Жёсткая блокировка `/rest/*` может нарушить работу:

- внешних приложений;
- вебхуков;
- интеграций CRM;
- телефонии;
- BI/отчётности;
- внутренних сервисов.

Поэтому фильтр ограничен подозрительными методами и автоматизированными User-Agent.
