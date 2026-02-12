# Конспект: Настройка DNS модуля для v2-ha-voting-app

**Дата:** 2026-02-12  
**Проект:** v2-ha-voting-app  
**Цель:** Настроить публичный домен с HTTPS для voting приложения

---

## 📋 Содержание

1. [Исходная ситуация](#исходная-ситуация)
2. [Проблемы и их решения](#проблемы-и-их-решения)
3. [Финальная конфигурация](#финальная-конфигурация)
4. [Архитектура](#архитектура)
5. [Команды для проверки](#команды-для-проверки)
6. [Уроки и best practices](#уроки-и-best-practices)

---

## 🎯 Исходная ситуация

### Что было:
- ✅ Инфраструктура AWS полностью развернута (VPC, EC2, ALB, NLB, RDS, Redis)
- ✅ Приложение работает через ALB DNS: `v2-lwinux--alb-360370130.eu-central-1.elb.amazonaws.com`
- ✅ Есть домен `diogohack.shop` в Route53
- ❌ Нет красивого домена и HTTPS

### Что хотели:
- Доступ через домен: `lwinux.diogohack.shop`
- HTTPS с автоматическим сертификатом
- Редирект HTTP → HTTPS
- Path-based routing для разных частей приложения

---

## ❌ Проблемы и их решения

### Проблема #1: Несколько Hosted Zones с одинаковым именем

**Ошибка:**
```
Error: multiple Route 53 Hosted Zones matched; 
use additional constraints to reduce matches to a single Route 53 Hosted Zone
```

**Причина:**
В AWS было **две публичные зоны** `diogohack.shop`:
- Zone 1: `Z08637683JCBTPDQE9SFN` (7 записей - почти пустая)
- Zone 2: `Z08938612OTP6OO74AL1M` (128 записей - рабочая) ✅

**Решение:**
Добавили параметр `zone_id` в DNS модуль для явного указания зоны.

**Изменения в `modules/dns/variables.tf`:**
```terraform
variable "zone_id" {
  description = "Route53 Hosted Zone ID (optional). Use this when multiple zones with the same name exist."
  type        = string
  default     = null
}
```

**Изменения в `modules/dns/main.tf`:**
```terraform
data "aws_route53_zone" "zone" {
  zone_id      = var.zone_id != null ? var.zone_id : null
  name         = var.zone_id == null ? "${var.dns_zone_name}." : null
  private_zone = var.zone_id == null ? false : null
}
```

**Использование в `env/dev/main.tf`:**
```terraform
module "dns" {
  source = "../../modules/dns"

  dns_zone_name = "diogohack.shop"
  zone_id       = "Z08938612OTP6OO74AL1M"  # Явно указываем рабочую зону
  domain = {
    dev  = "lwinux"
    prod = "lwinux"
  }
  alb_dns_name = aws_lb.alb.dns_name
}
```

---

### Проблема #2: Terraform workspace "default" вместо "dev"

**Ошибка:**
```
Error: Error in function call
Call to function "lookup" failed: lookup failed to find key "default"
terraform.workspace is "default"
var.domain is map of string with 2 elements (dev, prod)
```

**Причина:**
Terraform работал в workspace "default", но в `domain` map были только ключи `{dev, prod}`.

**Решение:**
Добавили fallback в `lookup()` и ключ "default" в map.

**Изменения в `modules/dns/main.tf`:**
```terraform
# До исправления:
name = "${lookup(var.domain, terraform.workspace)}.${data.aws_route53_zone.zone.name}"

# После исправления (с fallback):
name = "${lookup(var.domain, terraform.workspace, lookup(var.domain, "dev"))}.${data.aws_route53_zone.zone.name}"
```

**И добавили в `modules/dns/variables.tf`:**
```terraform
variable "domain" {
  default = {
    default = "dev"  # Workspace "default" использует subdomain "dev"
    dev     = "dev"
    prod    = "www"
  }
}
```

**Теперь работает в любом workspace!**

---

### Проблема #3: Конфликт A-record vs CNAME

**Ошибка #1 (попытка создать CNAME):**
```
Error: creating Route53 Record: RRSet of type CNAME with DNS name lwinux.diogohack.shop. 
is not permitted as it conflicts with other records with the same DNS name
```

**Причина:**
В Route53 уже была A-запись (alias) `lwinux.diogohack.shop`, а Terraform пытался создать CNAME с тем же именем. По правилам DNS это невозможно.

**Попытка решения:**
Удалили A-запись в Route53 → Terraform создал CNAME

**Ошибка #2 (после удаления из state):**
```
Error: Tried to create resource record set [name='lwinux.diogohack.shop.', type='CNAME'] 
but it already exists
```

**Причина:**
CNAME уже была создана в Route53 на предыдущем apply, но мы удалили её из Terraform state. Terraform пытался создать заново.

**Финальное решение:**
```bash
# Импортировали существующую CNAME запись в Terraform state
terraform import module.dns.aws_route53_record.app Z08938612OTP6OO74AL1M_lwinux.diogohack.shop._CNAME
```

---

### Проблема #4: Невалидированный ACM сертификат

**Ошибка:**
```
Error: creating ELBv2 Listener: api error UnsupportedCertificate: 
The certificate must have a fully-qualified domain name, 
a supported signature, and a supported key size.
```

**Причина:**
- ACM сертификат создан, но НЕ валидирован (статус: PENDING_VALIDATION)
- DNS validation records не были созданы из-за конфликта с A-записью
- ALB listener не может использовать невалидированный сертификат

**Решение:**
1. Очистили state от частично созданных ресурсов
2. Удалили невалидированные сертификаты в AWS Console
3. Импортировали CNAME запись
4. Применили ресурсы поэтапно с `-target`:
   ```bash
   terraform apply -target=module.dns.aws_acm_certificate.cert
   terraform apply -target=module.dns.aws_route53_record.cert_validation
   terraform apply  # Остальное
   ```

---

### Проблема #5: Циклическая зависимость for_each

**Ошибка:**
```
Error: Invalid for_each argument
aws_acm_certificate.cert.domain_validation_options is known only after apply
```

**Причина:**
`cert_validation` resource использует `for_each` на основе атрибута сертификата, который еще не создан.

**Решение:**
Использовали поэтапный apply с `-target`:
1. Сначала создали сертификат
2. Потом создали validation records (теперь сертификат известен)
3. Затем всё остальное

---

## ✅ Финальная конфигурация

### Структура DNS модуля

```
modules/dns/
├── main.tf          - Основная логика (data source, records, ACM)
├── variables.tf     - Входные параметры (zone_id, domain, alb_dns_name)
├── outputs.tf       - Выходные значения (zone_id, certificate_arn, app_domain)
├── README.md        - Документация модуля
└── CHANGELOG.md     - История изменений
```

### Ключевые параметры

**В `env/dev/main.tf`:**
```terraform
module "dns" {
  source = "../../modules/dns"

  dns_zone_name = "diogohack.shop"
  zone_id       = "Z08938612OTP6OO74AL1M"  # Конкретная зона (2 зоны существуют)
  domain = {
    dev  = "lwinux"   # dev workspace → lwinux.diogohack.shop
    prod = "lwinux"   # prod workspace → lwinux.diogohack.shop
  }
  alb_dns_name = aws_lb.alb.dns_name
}
```

### Что создает модуль

1. **CNAME запись:**
   ```
   lwinux.diogohack.shop → CNAME → v2-lwinux--alb-360370130.eu-central-1.elb.amazonaws.com
   TTL: 300
   ```

2. **ACM сертификат:**
   ```
   Domain: lwinux.diogohack.shop
   ARN: arn:aws:acm:eu-central-1:686699774218:certificate/91929a30-ecfa-4002-a505-6d5c3d6c278b
   Validation: DNS (автоматическая)
   Status: ISSUED (после 5-10 минут)
   ```

3. **DNS validation записи:**
   ```
   _xxxxxxxxx.lwinux.diogohack.shop → CNAME → _xxxxx.acm-validations.aws
   TTL: 60
   ```

### HTTPS конфигурация

**HTTPS Listener (port 443):**
```terraform
resource "aws_lb_listener" "alb_https" {
  load_balancer_arn = aws_lb.alb.arn
  port              = 443
  protocol          = "HTTPS"
  ssl_policy        = "ELBSecurityPolicy-2016-08"
  certificate_arn   = module.dns.certificate_arn  # Из DNS модуля

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.vote_tg.arn
  }
}
```

**HTTP Redirect (port 80 → 443):**
```terraform
resource "aws_lb_listener" "alb_http_redirect" {
  load_balancer_arn = aws_lb.alb.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type = "redirect"
    redirect {
      port        = "443"
      protocol    = "HTTPS"
      status_code = "HTTP_301"
    }
  }
}
```

**Path-based routing rules:**
```terraform
# /result → result target group
resource "aws_lb_listener_rule" "result_path" {
  listener_arn = aws_lb_listener.alb_https.arn
  priority     = 100
  
  action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.result_tg.arn
  }
  
  condition {
    path_pattern {
      values = ["/result", "/result/*"]
    }
  }
}

# /projects/ironhack/voting-app → vote target group
resource "aws_lb_listener_rule" "ironhack_voting" {
  listener_arn = aws_lb_listener.alb_https.arn
  priority     = 50
  
  action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.vote_tg.arn
  }
  
  condition {
    host_header {
      values = ["lwinux.diogohack.shop", "diogohack.shop"]
    }
  }
  
  condition {
    path_pattern {
      values = ["/projects/ironhack/voting-app*"]
    }
  }
}
```

---

## 🏗️ Архитектура

### Схема DNS и SSL

```
Internet
    ↓
[Регистратор домена]
    ↓ (NS записи делегированы на Route53)
Route53 Hosted Zone: diogohack.shop (Z08938612OTP6OO74AL1M)
    ├─ CNAME: lwinux.diogohack.shop → ALB DNS
    └─ CNAME: _xxxxx.lwinux.diogohack.shop → ACM validation
    ↓
AWS Certificate Manager (ACM)
    └─ Certificate: lwinux.diogohack.shop (ISSUED)
    ↓
Application Load Balancer (ALB)
    ├─ HTTPS Listener (port 443) + ACM Certificate
    │   ├─ Default → Vote Target Group
    │   ├─ /result/* → Result Target Group
    │   └─ /projects/ironhack/voting-app* → Vote Target Group
    │
    └─ HTTP Listener (port 80) → Redirect to HTTPS
    ↓
Target Groups
    ├─ vote_tg (port 8080) → Frontend Instances
    ├─ result_tg (port 8081) → Frontend Instances
    └─ backend_tg (port 8080) → Worker Instances (via NLB)
```

### Routing таблица

| URL | Протокол | Куда идет |
|-----|----------|-----------|
| `http://lwinux.diogohack.shop` | HTTP | → Redirect to HTTPS (301) |
| `https://lwinux.diogohack.shop/` | HTTPS | → Vote app (port 8080) |
| `https://lwinux.diogohack.shop/result` | HTTPS | → Result app (port 8081) |
| `https://lwinux.diogohack.shop/projects/ironhack/voting-app` | HTTPS | → Vote app (port 8080) |

---

## 🔧 Процесс деплоя (пошагово)

### Шаг 1: Проверка существующих зон

```bash
# Найти все зоны diogohack.shop
aws route53 list-hosted-zones --query "HostedZones[?Name=='diogohack.shop.']" --output table

# Результат:
# Zone 1: Z08637683JCBTPDQE9SFN (7 записей)
# Zone 2: Z08938612OTP6OO74AL1M (128 записей) ← Рабочая зона
```

### Шаг 2: Конфигурация модуля с zone_id

```terraform
module "dns" {
  source = "../../modules/dns"

  dns_zone_name = "diogohack.shop"
  zone_id       = "Z08938612OTP6OO74AL1M"  # Явно указываем зону
  domain = {
    dev  = "lwinux"
    prod = "lwinux"
  }
  alb_dns_name = aws_lb.alb.dns_name
}
```

### Шаг 3: Удаление конфликтующей A-записи

**Проблема:** В Route53 была A-запись `lwinux.diogohack.shop`, блокирующая создание CNAME.

**Решение:** Удалили A-запись через AWS Console.

### Шаг 4: Очистка state от частично созданных ресурсов

```bash
cd /home/vmadmin/WORK/lwinux/lwinux_projects/v2-ha-voting-app/infra/terraform/env/dev

# Удалить частично созданные ресурсы
terraform state rm module.dns.aws_acm_certificate.cert
terraform state rm module.dns.aws_acm_certificate_validation.cert
terraform state rm module.dns.aws_route53_record.app
terraform state rm 'module.dns.aws_route53_record.cert_validation["lwinux.diogohack.shop"]'
terraform state rm aws_lb_listener.alb_http_redirect
```

### Шаг 5: Импорт существующей CNAME записи

```bash
# CNAME была создана на предыдущем apply, импортировали её
terraform import module.dns.aws_route53_record.app Z08938612OTP6OO74AL1M_lwinux.diogohack.shop._CNAME
```

### Шаг 6: Поэтапный apply с -target

```bash
# 1. Создать ACM сертификат
terraform apply -target=module.dns.aws_acm_certificate.cert -auto-approve

# 2. Создать validation records и дождаться валидации (5-10 минут)
terraform apply -target=module.dns.aws_route53_record.cert_validation \
                -target=module.dns.aws_acm_certificate_validation.cert

# 3. Создать HTTPS listeners и rules
terraform apply
```

---

## 📊 Финальные outputs

```bash
terraform output
```

**Результат:**
```
alb_arn = "arn:aws:elasticloadbalancing:eu-central-1:686699774218:loadbalancer/app/v2-lwinux--alb/6c5343c70a0a1a3e"
alb_dns_name = "v2-lwinux--alb-360370130.eu-central-1.elb.amazonaws.com"
alb_zone_id = "Z215JYRZR1TBD5"
app_domain = "lwinux.diogohack.shop"
certificate_arn = "arn:aws:acm:eu-central-1:686699774218:certificate/91929a30-ecfa-4002-a505-6d5c3d6c278b"
dns_zone_id = "Z08938612OTP6OO74AL1M"

# ... остальные outputs ...
```

---

## 🔍 Команды для проверки

### Проверка DNS

```bash
# 1. Проверить CNAME запись
dig lwinux.diogohack.shop +short
# Ожидаемый результат: v2-lwinux--alb-360370130.eu-central-1.elb.amazonaws.com

# 2. Проверить NS делегирование домена
dig diogohack.shop NS +short
# Должны быть AWS nameservers

# 3. Посмотреть все записи для lwinux
aws route53 list-resource-record-sets \
  --hosted-zone-id Z08938612OTP6OO74AL1M \
  --query "ResourceRecordSets[?contains(Name, 'lwinux')]"
```

### Проверка ACM сертификата

```bash
# Проверить статус сертификата
aws acm describe-certificate \
  --certificate-arn arn:aws:acm:eu-central-1:686699774218:certificate/91929a30-ecfa-4002-a505-6d5c3d6c278b \
  --region eu-central-1 \
  --query 'Certificate.{Status:Status,Domain:DomainName,ValidationStatus:DomainValidationOptions[0].ValidationStatus}'

# Ожидаемый результат:
# Status: ISSUED
# Domain: lwinux.diogohack.shop
# ValidationStatus: SUCCESS
```

### Проверка HTTPS

```bash
# 1. Проверить HTTPS доступность
curl -I https://lwinux.diogohack.shop
# Ожидаемый результат: HTTP/2 200 OK (без ошибок SSL)

# 2. Проверить HTTP redirect
curl -I http://lwinux.diogohack.shop
# Ожидаемый результат: 
# HTTP/1.1 301 Moved Permanently
# Location: https://lwinux.diogohack.shop/

# 3. Проверить path routing
curl -I https://lwinux.diogohack.shop/result
# Должен роутить на result target group

# 4. Проверить Ironhack path
curl -I https://lwinux.diogohack.shop/projects/ironhack/voting-app
# Должен роутить на vote target group
```

### Проверка в браузере

```
https://lwinux.diogohack.shop/              → Vote app
https://lwinux.diogohack.shop/result        → Result app
http://lwinux.diogohack.shop                → Redirect to HTTPS
```

---

## 📝 Уроки и Best Practices

### ✅ Что сделали правильно:

1. **Использовали переменную zone_id** для ситуации с несколькими зонами
2. **Добавили fallback в lookup()** для работы в любом workspace
3. **Импортировали существующие ресурсы** вместо их пересоздания
4. **Использовали -target** для разрешения циклических зависимостей
5. **HTTPS по умолчанию** с автоматическим redirect HTTP → HTTPS
6. **ACM автоматическая валидация** через DNS (не нужно вручную)
7. **Подробные комментарии на английском** для будущего понимания
8. **Модульная структура** - DNS вынесен в отдельный модуль
9. **Секционирование** - код разделен на логические блоки с комментариями

### ⚠️ Что можно улучшить:

1. **A-record alias вместо CNAME** для ALB (лучшая практика AWS):
   - Быстрее резолвится
   - Бесплатно (CNAME запросы платные)
   - Можно использовать на apex домене (diogohack.shop)

2. **Workspace management** - использовать именованные workspaces (dev, prod) вместо "default"

3. **Terraform state locking** - убедиться что используется DynamoDB для блокировок

4. **Мониторинг сертификатов** - настроить CloudWatch алерты на expiration (ACM обновляется автоматически, но всё же)

### 🎓 Важные технические детали:

**Почему CNAME конфликтует с A-записью:**
- DNS стандарт RFC 1034: CNAME запись не может сосуществовать с другими типами записей для того же имени
- Исключение: DNSSEC записи (RRSIG, NSEC)

**Почему ACM требует validation:**
- AWS должен убедиться что вы владеете доменом
- DNS validation - автоматический способ (создаются временные CNAME записи)
- Email validation - альтернатива (требует ручного подтверждения)

**Почему Terraform ждет validation:**
- `aws_acm_certificate_validation` - meta-resource
- Блокирует apply до получения статуса ISSUED
- Таймаут по умолчанию: 45 минут

**for_each с unknown values:**
- Terraform не может создать resource с `for_each` если ключи неизвестны до apply
- Решение: либо статические ключи, либо поэтапный apply с `-target`

---

## 🎯 Итоговый чеклист для будущих деплоев

### Перед apply:

- [ ] Проверить существующие Hosted Zones (aws route53 list-hosted-zones)
- [ ] Проверить конфликтующие DNS записи в Route53 Console
- [ ] Убедиться что домен делегирован на Route53 NS серверы
- [ ] Проверить terraform workspace (terraform workspace show)
- [ ] Проверить AWS credentials (aws sts get-caller-identity)
- [ ] Сделать backup tfstate из S3 (на всякий случай)

### Во время apply:

- [ ] Использовать `-target` для поэтапного создания (если нужно)
- [ ] Не прерывать процесс во время ACM validation (5-10 минут)
- [ ] Мониторить статус в AWS Console (Certificate Manager)

### После apply:

- [ ] Проверить DNS резолвинг (dig)
- [ ] Проверить HTTPS доступность (curl или браузер)
- [ ] Проверить HTTP redirect
- [ ] Проверить path-based routing
- [ ] Проверить SSL сертификат в браузере (должен быть valid)
- [ ] Обновить документацию

---

## 📁 Измененные файлы

### DNS модуль:

```
modules/dns/main.tf          ✅ Добавлен zone_id lookup, английские комментарии
modules/dns/variables.tf     ✅ Добавлена переменная zone_id, fallback для workspace
modules/dns/outputs.tf       ✅ Улучшены описания
modules/dns/README.md        ✅ Новый - полная документация
modules/dns/CHANGELOG.md     ✅ Новый - история изменений
```

### Environment:

```
env/dev/main.tf              ✅ Добавлен zone_id, секционирование, английские комментарии
env/dev/outputs.tf           ✅ Добавлены DNS outputs, секционирование
env/dev/variables.tf         ✅ Удалена неиспользуемая переменная alb_records
env/dev/CHANGES.md           ✅ Новый - документация изменений
```

---

## 🚀 Финальные команды для деплоя

```bash
# Перейти в директорию
cd /home/vmadmin/WORK/lwinux/lwinux_projects/v2-ha-voting-app/infra/terraform/env/dev

# Убедиться что в aws-vault (если нет - запустить)
aws-vault exec ironhack --duration=4h

# Проверить workspace
terraform workspace show

# Применить изменения поэтапно
terraform apply -target=module.dns.aws_acm_certificate.cert -auto-approve
terraform apply -target=module.dns.aws_route53_record.cert_validation \
                -target=module.dns.aws_acm_certificate_validation.cert
terraform apply

# Или просто (если state чистый):
terraform apply
```

---

## 🐛 Troubleshooting

### Ошибка: "multiple Route 53 Hosted Zones matched"
**Решение:** Добавить `zone_id` параметр

### Ошибка: "CNAME conflicts with other records"
**Решение:** Удалить конфликтующую A/AAAA/MX запись

### Ошибка: "UnsupportedCertificate"
**Решение:** Дождаться валидации сертификата (5-10 минут)

### Ошибка: "Invalid for_each argument"
**Решение:** Использовать поэтапный apply с `-target`

### Ошибка: "lookup failed to find key"
**Решение:** Добавить ключ в domain map или использовать fallback

---

## 📊 Ресурсы и ссылки

### AWS Resources:
- Hosted Zone: `Z08938612OTP6OO74AL1M` (diogohack.shop)
- Certificate: `arn:aws:acm:eu-central-1:686699774218:certificate/91929a30-ecfa-4002-a505-6d5c3d6c278b`
- ALB: `v2-lwinux--alb-360370130.eu-central-1.elb.amazonaws.com`
- Region: `eu-central-1` (Frankfurt)

### Terraform Resources:
- S3 Backend: `lwinux-tfstate-1631b374`
- State Key: `v2-ha-voting-app/dev/terraform.tfstate`
- Workspace: `default` (используется как dev)

### URLs приложения:
- Vote app: `https://lwinux.diogohack.shop/`
- Result app: `https://lwinux.diogohack.shop/result`
- Ironhack path: `https://lwinux.diogohack.shop/projects/ironhack/voting-app`

---

## 💰 Стоимость

### Новые ресурсы (добавлены сегодня):
- ACM Certificate: **$0/месяц** (бесплатно)
- Route53 queries: **~$0.40/месяц** за 1 млн запросов
- Route53 Hosted Zone: **$0.50/месяц** (уже была)

### Общая инфраструктура:
- 4 EC2 instances: ~$50-80/месяц
- 2 NAT Gateways: ~$65/месяц
- ALB + NLB: ~$20/месяц
- RDS PostgreSQL: ~$15-30/месяц
- ElastiCache Redis: ~$15-20/месяц
- **ИТОГО: ~$165-215/месяц**

---

## 🎓 Выводы

### Ключевые моменты:

1. **AWS может иметь несколько зон с одним именем** - всегда проверяйте zone_id
2. **DNS записи имеют строгие правила** - CNAME не сочетается с другими типами
3. **ACM валидация занимает время** - 5-10 минут для DNS validation
4. **Terraform state критичен** - при ошибках нужно очищать state от partial resources
5. **Поэтапный apply полезен** - `-target` решает проблемы циклических зависимостей
6. **Workspace naming важен** - используйте именованные workspaces (dev, prod)
7. **Комментарии на английском** - стандарт в production коде
8. **Модульность** - DNS вынесен в отдельный модуль для переиспользования

### Что работает:

✅ Домен: `lwinux.diogohack.shop`  
✅ HTTPS с валидным сертификатом  
✅ Автоматический HTTP → HTTPS redirect  
✅ Path-based routing (/result, /projects/ironhack/voting-app)  
✅ High availability (multi-AZ)  
✅ Security groups настроены  
✅ Backend изолирован в private subnets  

---

## 🔮 Следующие шаги

### Возможные улучшения:

1. **Перейти на A-record alias** вместо CNAME (лучше для ALB)
2. **Добавить prod environment** (отдельный workspace)
3. **Настроить CloudFront** для CDN (опционально)
4. **Добавить WAF** для защиты от атак (опционально)
5. **Настроить мониторинг** (CloudWatch alarms для ALB, сертификата)
6. **Создать prod workspace** для production деплоя
7. **Добавить CI/CD** для автоматического деплоя

### Для production:

- [ ] Изменить пароль RDS с "postgres" на сильный
- [ ] Ограничить `my_ip_cidr` от 0.0.0.0/0 до конкретного IP
- [ ] Включить deletion protection на критичных ресурсах
- [ ] Настроить backup для RDS
- [ ] Добавить CloudWatch logs
- [ ] Настроить SSL policy на более строгий (ELBSecurityPolicy-TLS13)

---

## 📞 Контакты и ссылки

**AWS Console:**
- Route53: https://console.aws.amazon.com/route53
- Certificate Manager: https://console.aws.amazon.com/acm
- EC2 Load Balancers: https://console.aws.amazon.com/ec2/v2/home?region=eu-central-1#LoadBalancers

**Документация:**
- Terraform AWS Provider: https://registry.terraform.io/providers/hashicorp/aws/latest/docs
- ACM DNS Validation: https://docs.aws.amazon.com/acm/latest/userguide/dns-validation.html
- Route53 Alias vs CNAME: https://docs.aws.amazon.com/Route53/latest/DeveloperGuide/resource-record-sets-choosing-alias-non-alias.html

---

**Создано:** 2026-02-12  
**Автор:** Terraform Configuration Team  
**Проект:** v2-ha-voting-app  
**Статус:** ✅ DNS и HTTPS настроены и работают
