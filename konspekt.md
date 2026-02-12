# Конспект развертывания проекта v2-ha-voting-app

**Дата:** 12 февраля 2026  
**Проект:** v2-ha-voting-app - High Availability Voting Application на AWS  
**Регион:** eu-central-1 (Frankfurt)

---

## Содержание
1. [Начальная настройка Git](#1-начальная-настройка-git)
2. [Terraform Bootstrap - создание S3 backend](#2-terraform-bootstrap---создание-s3-backend)
3. [Terraform Infrastructure - создание ресурсов AWS](#3-terraform-infrastructure---создание-ресурсов-aws)
4. [Docker - сборка и публикация образов](#4-docker---сборка-и-публикация-образов)
5. [Ansible - развертывание приложения](#5-ansible---развертывание-приложения)
6. [Отладка приложения](#6-отладка-приложения)
7. [Итоговые endpoints и доступы](#7-итоговые-endpoints-и-доступы)

---

## 1. Начальная настройка Git

### Проблема
```bash
error: src refspec main does not match any
```

### Решение
```bash
cd /home/vmadmin/WORK/lwinux/lwinux_projects/v2-ha-voting-app
git init
git add .
git commit -m "Initial commit"
git branch -M main
git remote add origin <your-repo-url>
git push -u origin main
```

---

## 2. Terraform Bootstrap - создание S3 backend

### 2.1. Исправление дублирующихся провайдеров

**Проблема:** Дублирование конфигурации провайдеров в `bootstrap/main.tf` и `bootstrap/providers.tf`

**Решение:** Удалили блоки `terraform` и `provider` из `bootstrap/main.tf`, оставили только в `bootstrap/providers.tf`

### 2.2. Смена региона с eu-west-3 на eu-central-1

**Причина:** Превышен лимит VPC в регионе eu-west-3

**Файлы для обновления:**
- `infra/terraform/bootstrap/backend.tfvars`
- `infra/terraform/bootstrap/backend.tf`
- `infra/terraform/env/dev/backend.tf`
- `infra/terraform/env/dev/main.tf`
- `infra/terraform/env/dev/variables.tf`
- `infra/terraform/env/dev/terraform.tfvars`

**Изменения в `bootstrap/backend.tfvars`:**
```hcl
region         = "eu-central-1"  # было eu-west-3
prefix         = "lwinux"
project_name   = "v2-ha-voting-app"
environment    = "dev"
aws_account_id = "686699774218"
```

### 2.3. Создание S3 bucket для Terraform state

```bash
cd infra/terraform/bootstrap

# Временно отключаем remote backend для создания бакета
mv backend.tf backend.tf.bak

# Инициализация с local state
terraform init

# Создание S3 bucket
terraform apply -var-file=backend.tfvars

# Output: bucket_name = "lwinux-tfstate-1631b374"

# Восстанавливаем backend configuration
mv backend.tf.bak backend.tf
```

**Обновили `bootstrap/backend.tf`:**
```hcl
terraform {
  backend "s3" {
    bucket  = "lwinux-tfstate-1631b374"  # новый bucket
    key     = "v2-ha-voting-app/bootstrap/terraform.tfstate"
    region  = "eu-central-1"
    encrypt = true
  }
}
```

**Миграция state в S3:**
```bash
terraform init -migrate-state
# Ответить "yes" на вопрос о миграции
```

---

## 3. Terraform Infrastructure - создание ресурсов AWS

### 3.1. Обновление конфигурации dev окружения

**Обновили `env/dev/variables.tf`:**
```hcl
variable "project_name" {
  default = "v2-ha-voting-app"  # было ha-voting-app
}

variable "prefix" {
  default = "v2-lwinux-"  # было lwinux-
}

variable "aws_region" {
  default = "eu-central-1"  # было eu-west-3
}

variable "key_name" {
  default = "alex-frankfurt-key"  # было lily-terraform-feb-2026-eu-central-1
}
```

**Обновили `env/dev/terraform.tfvars`:**
```hcl
project_name = "v2-ha-voting-app"
prefix       = "v2-lwinux-"

vpc = {
  name             = "v2-ha-voting-app-vpc"
  cidr_block       = "10.0.0.0/16"
  instance_tenancy = "default"
}

subnets = {
  public_a = {
    cidr_block  = "10.0.1.0/24"
    subnet_name = "public-a"
    az          = "eu-central-1a"  # было eu-west-3a
  }
  public_b = {
    cidr_block  = "10.0.3.0/24"
    subnet_name = "public-b"
    az          = "eu-central-1b"  # было eu-west-3b
  }
  private_a = {
    cidr_block  = "10.0.2.0/24"
    subnet_name = "private-a"
    az          = "eu-central-1a"
  }
  private_b = {
    cidr_block  = "10.0.4.0/24"
    subnet_name = "private-b"
    az          = "eu-central-1b"
  }
}

# Учетные данные PostgreSQL
username = "postgres"
password = "postgres"
```

**Обновили `env/dev/backend.tf`:**
```hcl
terraform {
  backend "s3" {
    bucket  = "lwinux-tfstate-1631b374"
    key     = "v2-ha-voting-app/dev/terraform.tfstate"
    region  = "eu-central-1"
    encrypt = true
  }
  
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = ">= 5.0"
    }
    random = {
      source  = "hashicorp/random"
      version = ">= 3.1.0"
    }
  }
}
```

**Добавили `db_name` в модуль RDS (`env/dev/main.tf`):**
```hcl
module "rds" {
  source               = "../../modules/postgres"
  name                 = "${var.prefix}rds"
  db_name              = "postgres"  # ДОБАВЛЕНО
  username             = var.username
  password             = var.password
  # ...
}
```

### 3.2. Создание инфраструктуры

```bash
cd infra/terraform/env/dev

# Инициализация с новым backend
terraform init

# Проверка плана
terraform plan

# Создание ресурсов (занимает ~15-20 минут)
terraform apply

# Сохранение outputs
terraform output -json > terraform-outputs.json
```

### 3.3. Созданные ресурсы

**EC2 Instances:**
- `v2-lwinux--frontend-1`: 54.93.239.165 (public), 10.0.1.36 (private)
- `v2-lwinux--frontend-2`: 63.177.98.24 (public), 10.0.3.173 (private)
- `v2-lwinux--worker-1`: 10.0.2.35 (private only)
- `v2-lwinux--worker-2`: 10.0.4.34 (private only)

**Load Balancers:**
- ALB (Application Load Balancer): `v2-lwinux--alb-360370130.eu-central-1.elb.amazonaws.com`
- NLB (Network Load Balancer): `v2-lwinux--nlb-7a906df38c5c1e0f.elb.eu-central-1.amazonaws.com`

**RDS PostgreSQL:**
- Endpoint: `v2-lwinux-rds.cbamuw2quynv.eu-central-1.rds.amazonaws.com:5432`
- Database: `postgres`
- Username: `postgres`
- Password: `postgres`

**ElastiCache Redis:**
- Endpoint: `v2-lwinux-v2-ha-voting-app-redis-cluster.fcwbv3.0001.euc1.cache.amazonaws.com:6379`

**SSH Key:**
- Name: `alex-frankfurt-key`
- Location: `~/.ssh/alex-frankfurt-key.pem`

---

## 4. Docker - сборка и публикация образов

### 4.1. Создание скрипта для сборки и push

**Файл: `app/build-and-push.sh`**
```bash
#!/bin/bash
set -e

DOCKER_USER="u745"
VERSION="v1.0"

echo "Building Docker images..."

# Build vote app
cd vote
docker build -t ${DOCKER_USER}/vote:${VERSION} .
docker tag ${DOCKER_USER}/vote:${VERSION} ${DOCKER_USER}/vote:latest
cd ..

# Build result app
cd result
docker build -t ${DOCKER_USER}/result:${VERSION} .
docker tag ${DOCKER_USER}/result:${VERSION} ${DOCKER_USER}/result:latest
cd ..

# Build worker app
cd worker
docker build -t ${DOCKER_USER}/worker:${VERSION} .
docker tag ${DOCKER_USER}/worker:${VERSION} ${DOCKER_USER}/worker:latest
cd ..

echo "Logging in to Docker Hub..."
docker login

echo "Pushing images to Docker Hub..."
docker push ${DOCKER_USER}/vote:${VERSION}
docker push ${DOCKER_USER}/vote:latest
docker push ${DOCKER_USER}/result:${VERSION}
docker push ${DOCKER_USER}/result:latest
docker push ${DOCKER_USER}/worker:${VERSION}
docker push ${DOCKER_USER}/worker:latest

echo "Done! Images pushed to Docker Hub."
```

### 4.2. Выполнение сборки

```bash
cd app
chmod +x build-and-push.sh
./build-and-push.sh

# Введите учетные данные Docker Hub при запросе
```

### 4.3. Обновление docker-compose.deploy.yml

**Ключевые изменения:**
```yaml
version: "3.8"

services:
  vote:
    image: u745/vote:latest
    environment:
      REDIS_HOST: "v2-lwinux-v2-ha-voting-app-redis-cluster.fcwbv3.0001.euc1.cache.amazonaws.com"
      REDIS_PORT: 6379
    ports:
      - "80:80"

  result:
    image: u745/result:latest
    environment:
      # Переменные для pg.Pool (используются в server.js)
      PG_HOST: "v2-lwinux-rds.cbamuw2quynv.eu-central-1.rds.amazonaws.com"
      PG_PORT: "5432"
      PG_USER: "postgres"
      PG_PASSWORD: "postgres"
      PG_DATABASE: "postgres"
      
      # Переменные для psql CLI (дополнительные)
      PGHOST: "v2-lwinux-rds.cbamuw2quynv.eu-central-1.rds.amazonaws.com"
      PGPORT: "5432"
      PGUSER: "postgres"
      PGPASSWORD: 'postgres'
      PGDATABASE: "postgres"
      PGSSLMODE: "require"
      
      # Отключение строгой проверки SSL сертификата
      NODE_TLS_REJECT_UNAUTHORIZED: "0"
    ports:
      - "81:80"

  worker:
    image: u745/worker:latest
    environment:
      REDIS_HOST: "v2-lwinux-v2-ha-voting-app-redis-cluster.fcwbv3.0001.euc1.cache.amazonaws.com"
      REDIS_PORT: 6379
      DB_HOST: "v2-lwinux-rds.cbamuw2quynv.eu-central-1.rds.amazonaws.com"
      DB_USERNAME: "postgres"
      DB_PASSWORD: "postgres"
      DB_NAME: "postgres"
      DB_SSLMODE: "Require"
      DB_SSL_TRUST: "true"
      PGSSLMODE: "require"
      PGHOST: "v2-lwinux-rds.cbamuw2quynv.eu-central-1.rds.amazonaws.com"
      PGPORT: "5432"
      PGUSER: "postgres"
      PGPASSWORD: 'postgres'
      PGDATABASE: "postgres"
```

---

## 5. Ansible - развертывание приложения

### 5.1. Создание inventory.ini

**Файл: `infra/ansible/inventory.ini`**
```ini
[bastion]
v2-lwinux--frontend-1 ansible_host=54.93.239.165 ansible_user=ec2-user
v2-lwinux--frontend-2 ansible_host=63.177.98.24 ansible_user=ec2-user

[private]
v2-lwinux--worker-1 ansible_host=10.0.2.35 ansible_user=ec2-user
v2-lwinux--worker-2 ansible_host=10.0.4.34 ansible_user=ec2-user

[frontend:children]
bastion

[worker:children]
private

[all:vars]
ansible_ssh_private_key_file=~/.ssh/alex-frankfurt-key.pem
ansible_ssh_common_args='-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null'

[private:vars]
ansible_ssh_common_args='-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ProxyCommand="ssh -W %h:%p -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -i ~/.ssh/alex-frankfurt-key.pem ec2-user@54.93.239.165"'
```

**Важно:** 
- Bastion host (frontend-1) используется как jump host для доступа к private инстансам
- В ProxyCommand добавлены опции `-o StrictHostKeyChecking=no` для автоматического принятия SSH ключей

### 5.2. Создание ansible.cfg

**Файл: `infra/ansible/ansible.cfg`**
```ini
[defaults]
inventory = inventory.ini
host_key_checking = False
timeout = 30
pipelining = True

[ssh_connection]
ssh_args = -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null
```

### 5.3. Проверка подключения

```bash
cd infra/ansible

# Проверка доступности всех хостов
ansible all -m ping

# Ожидаемый результат:
# v2-lwinux--frontend-1 | SUCCESS => { "changed": false, "ping": "pong" }
# v2-lwinux--frontend-2 | SUCCESS => { "changed": false, "ping": "pong" }
# v2-lwinux--worker-1 | SUCCESS => { "changed": false, "ping": "pong" }
# v2-lwinux--worker-2 | SUCCESS => { "changed": false, "ping": "pong" }
```

### 5.4. Выполнение playbooks

```bash
cd infra/ansible

# 1. Установка базовых пакетов (Docker, Docker Compose)
ansible-playbook playbook/01_base.yml

# 2. Копирование docker-compose файла и запуск контейнеров
ansible-playbook playbook/02_run_containers.yml

# Проверка статуса контейнеров
ansible all -m shell -a "docker ps --format 'table {{.Names}}\t{{.Status}}'"
```

### 5.5. Исправление проблемы с SSH к private hosts

**Проблема:**
```
Host key verification failed
```

**Решение:** Обновили `ansible_ssh_common_args` в секции `[private:vars]` в `inventory.ini`, добавив `-o StrictHostKeyChecking=no` в сам ProxyCommand:

```ini
[private:vars]
ansible_ssh_common_args='-o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o ProxyCommand="ssh -W %h:%p -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -i ~/.ssh/alex-frankfurt-key.pem ec2-user@54.93.239.165"'
```

---

## 6. Отладка приложения

### 6.1. Проблема: Result app не подключается к PostgreSQL

**Симптомы:**
```bash
docker logs app-result
# Output: Waiting for db
```

**Проверка сетевой доступности:**
```bash
# Проверка доступности RDS из контейнера
ansible bastion -m shell -a "docker exec app-result nc -zv v2-lwinux-rds.cbamuw2quynv.eu-central-1.rds.amazonaws.com 5432" -l v2-lwinux--frontend-1

# Результат: Connection succeeded
```

**Проверка переменных окружения в контейнере:**
```bash
ansible bastion -m shell -a "docker exec app-result env | grep -E 'PG|PGHOST'" -l v2-lwinux--frontend-1
```

**Проблема 1:** `result/server.js` использует переменные `PG_HOST`, `PG_PORT`, `PG_USER`, `PG_PASSWORD`, `PG_DATABASE`, но они не были установлены в `docker-compose.deploy.yml`

**Решение 1:** Добавили переменные в `docker-compose.deploy.yml`:
```yaml
result:
  environment:
    PG_HOST: "v2-lwinux-rds.cbamuw2quynv.eu-central-1.rds.amazonaws.com"
    PG_PORT: "5432"
    PG_USER: "postgres"
    PG_PASSWORD: "postgres"
    PG_DATABASE: "postgres"
```

**Проблема 2:** PostgreSQL требует SSL подключение, но Node.js `pg` клиент не проходил проверку сертификата

**Решение 2:** Добавили переменную для отключения строгой проверки SSL:
```yaml
result:
  environment:
    NODE_TLS_REJECT_UNAUTHORIZED: "0"
    PGSSLMODE: "require"
```

### 6.2. Проверка подключения к базе данных

**Установка PostgreSQL client на EC2:**
```bash
ansible bastion -b -m shell -a "yum install -y postgresql15" -l v2-lwinux--frontend-1
```

**Проверка таблицы votes:**
```bash
ansible bastion -m shell -a "PGPASSWORD=postgres psql -h v2-lwinux-rds.cbamuw2quynv.eu-central-1.rds.amazonaws.com -U postgres -d postgres -c 'SELECT * FROM votes;'" -l v2-lwinux--frontend-1
```

**Результат:**
```
       id        | vote 
-----------------+------
 30a160c1e96755b | b
 9f1b3a033e395ba | b
(2 rows)
```

### 6.3. Проверка статуса контейнеров

```bash
ansible all -m shell -a "docker ps --format 'table {{.Names}}\t{{.Status}}'"

# Результат:
# app-vote    | Up 2 hours (healthy)
# app-result  | Up 2 hours (healthy)
# app-worker  | Up 2 hours (healthy)
```

### 6.4. Добавление debug логов в result app

**Обновили `result/server.js`** для отладки:
```javascript
function getVotes(client) {
  console.log("Querying votes...");
  client.query('SELECT vote, COUNT(id) AS count FROM votes GROUP BY vote', [], function (err, result) {
    if (err) {
      console.error("Error performing query: " + err);
    } else {
      console.log("Query result:", JSON.stringify(result.rows));
      var votes = collectVotesFromResult(result);
      console.log("Collected votes:", JSON.stringify(votes));

      // Broadcast to both namespaces
      rootNamespace.emit("scores", JSON.stringify(votes));
      resultNamespace.emit("scores", JSON.stringify(votes));
      console.log("Emitted scores:", JSON.stringify(votes));
    }

    setTimeout(function () { getVotes(client); }, 1000);
  });
}
```

**Копирование обновленного файла в контейнер:**
```bash
cd infra/ansible

# Копируем на хост
ansible bastion -m copy -a "src=../../app/result/server.js dest=/tmp/server.js" -l v2-lwinux--frontend-1

# Копируем в контейнер и перезапускаем
ansible bastion -m shell -a "docker cp /tmp/server.js app-result:/usr/local/app/server.js && docker restart app-result" -l v2-lwinux--frontend-1

# Проверяем логи
ansible bastion -m shell -a "docker logs app-result --tail 40" -l v2-lwinux--frontend-1
```

**Результат логов:**
```
Querying votes...
Query result: [{"vote":"b","count":"2"}]
Collected votes: {"a":0,"b":2}
Emitted scores: {"a":0,"b":2}
```

---

## 7. Итоговые endpoints и доступы

### 7.1. Веб-приложение

**Vote App (голосование):**
```
http://v2-lwinux--alb-360370130.eu-central-1.elb.amazonaws.com/
```

**Result App (результаты):**
```
http://v2-lwinux--alb-360370130.eu-central-1.elb.amazonaws.com/result/
```

### 7.2. SSH доступ

**Frontend instances (прямой доступ):**
```bash
ssh -i ~/.ssh/alex-frankfurt-key.pem ec2-user@54.93.239.165
ssh -i ~/.ssh/alex-frankfurt-key.pem ec2-user@63.177.98.24
```

**Worker instances (через bastion):**
```bash
# Worker 1
ssh -i ~/.ssh/alex-frankfurt-key.pem -o ProxyCommand="ssh -W %h:%p -i ~/.ssh/alex-frankfurt-key.pem ec2-user@54.93.239.165" ec2-user@10.0.2.35

# Worker 2
ssh -i ~/.ssh/alex-frankfurt-key.pem -o ProxyCommand="ssh -W %h:%p -i ~/.ssh/alex-frankfurt-key.pem ec2-user@54.93.239.165" ec2-user@10.0.4.34
```

### 7.3. Базы данных

**PostgreSQL (RDS):**
```bash
psql -h v2-lwinux-rds.cbamuw2quynv.eu-central-1.rds.amazonaws.com -U postgres -d postgres
# Password: postgres
```

**Redis (ElastiCache):**
```bash
redis-cli -h v2-lwinux-v2-ha-voting-app-redis-cluster.fcwbv3.0001.euc1.cache.amazonaws.com -p 6379
```

---

## 8. Логика работы приложения

### 8.1. Архитектура

```
[User Browser] 
    ↓ HTTP
[ALB Load Balancer]
    ↓
[Vote App (Frontend-1/2)] → [Redis] ← [Worker App (Worker-1/2)] → [PostgreSQL]
    ↑                                                                      ↓
    └──────────────────────────────────────────────────────────────────────┘
[Result App (Frontend-1/2)] ← [PostgreSQL]
```

### 8.2. Компоненты

**Vote App (Python Flask):**
- Принимает голоса пользователей
- Генерирует уникальный `voter_id` и сохраняет в cookie
- Отправляет голос в Redis queue (`votes`)
- Порт: 80

**Worker App (C# .NET):**
- Читает голоса из Redis queue
- Создает таблицу `votes (id VARCHAR, vote VARCHAR)`
- При первом голосе → `INSERT INTO votes (id, vote) VALUES (@id, @vote)`
- При повторном голосе → `UPDATE votes SET vote = @vote WHERE id = @id`
- **Один voter_id = один голос в базе** (обновляется при изменении выбора)

**Result App (Node.js + Socket.IO):**
- Запрашивает данные из PostgreSQL каждую секунду
- Выполняет `SELECT vote, COUNT(id) AS count FROM votes GROUP BY vote`
- Отправляет результаты через WebSocket (Socket.IO) в браузер
- Real-time обновление без перезагрузки страницы
- Порт: 81

### 8.3. Почему всегда показывает "2 votes"

**Это правильное поведение!**

В базе данных хранятся **уникальные избиратели**, а не количество кликов:

```sql
SELECT * FROM votes;

       id        | vote 
-----------------+------
 30a160c1e96755b | b    ← Первый избиратель
 9f1b3a033e395ba | b    ← Второй избиратель
```

- Если вы голосуете повторно с того же браузера, ваш голос **обновляется**, а не добавляется
- `voter_id` генерируется случайно и сохраняется в cookie браузера
- Каждый браузер (устройство) = один уникальный голос
- Чтобы добавить больше голосов, нужно голосовать из **разных браузеров/устройств/режимов инкогнито**

---

## 9. Полезные команды для управления

### 9.1. Terraform

```bash
# Просмотр outputs
cd infra/terraform/env/dev
terraform output

# Обновление инфраструктуры
terraform apply

# Уничтожение ресурсов
terraform destroy
```

### 9.2. Ansible

```bash
cd infra/ansible

# Проверка доступности
ansible all -m ping

# Проверка статуса Docker
ansible all -m shell -a "docker ps"

# Перезапуск контейнеров
ansible all -m shell -a "cd /opt/app && docker-compose down && docker-compose up -d"

# Просмотр логов
ansible bastion -m shell -a "docker logs app-vote --tail 50" -l v2-lwinux--frontend-1
ansible bastion -m shell -a "docker logs app-result --tail 50" -l v2-lwinux--frontend-1
ansible worker -m shell -a "docker logs app-worker --tail 50" -l v2-lwinux--worker-1
```

### 9.3. Docker (на удаленных хостах)

```bash
# Подключение к хосту
ssh -i ~/.ssh/alex-frankfurt-key.pem ec2-user@54.93.239.165

# Статус контейнеров
docker ps

# Логи
docker logs app-vote -f
docker logs app-result -f
docker logs app-worker -f

# Проверка переменных окружения
docker exec app-result env

# Перезапуск
docker restart app-result

# Обновление образов
cd /opt/app
docker-compose pull
docker-compose up -d
```

### 9.4. База данных PostgreSQL

```bash
# Подключение к RDS
ansible bastion -m shell -a "PGPASSWORD=postgres psql -h v2-lwinux-rds.cbamuw2quynv.eu-central-1.rds.amazonaws.com -U postgres -d postgres -c 'SELECT * FROM votes;'" -l v2-lwinux--frontend-1

# Подсчет голосов по категориям
ansible bastion -m shell -a "PGPASSWORD=postgres psql -h v2-lwinux-rds.cbamuw2quynv.eu-central-1.rds.amazonaws.com -U postgres -d postgres -c 'SELECT vote, COUNT(id) AS count FROM votes GROUP BY vote;'" -l v2-lwinux--frontend-1

# Очистка таблицы (для тестирования)
ansible bastion -m shell -a "PGPASSWORD=postgres psql -h v2-lwinux-rds.cbamuw2quynv.eu-central-1.rds.amazonaws.com -U postgres -d postgres -c 'TRUNCATE TABLE votes;'" -l v2-lwinux--frontend-1
```

---

## 10. Troubleshooting

### 10.1. Контейнер не запускается

```bash
# Проверить логи
docker logs <container_name>

# Проверить переменные окружения
docker exec <container_name> env

# Проверить сетевую доступность
docker exec <container_name> nc -zv <host> <port>
```

### 10.2. Result app не обновляется

1. Проверить подключение к PostgreSQL:
```bash
docker exec app-result env | grep PG
```

2. Проверить логи result app:
```bash
docker logs app-result --tail 50
```

3. Обновить страницу в браузере (Ctrl+F5 или режим инкогнито)

4. Проверить настройки ALB для поддержки WebSocket:
   - Target group должен поддерживать sticky sessions
   - Health check должен быть на `/` для result app

### 10.3. Worker не обрабатывает голоса

```bash
# Проверить подключение к Redis
docker exec app-worker nc -zv <redis-endpoint> 6379

# Проверить подключение к PostgreSQL
docker exec app-worker nc -zv <rds-endpoint> 5432

# Проверить логи
docker logs app-worker --tail 100
```

### 10.4. Ansible не может подключиться к private hosts

Убедитесь, что:
1. SSH ключ существует: `ls -la ~/.ssh/alex-frankfurt-key.pem`
2. Права на ключ: `chmod 400 ~/.ssh/alex-frankfurt-key.pem`
3. Bastion host доступен: `ssh -i ~/.ssh/alex-frankfurt-key.pem ec2-user@54.93.239.165`
4. В `inventory.ini` правильно настроен ProxyCommand с `-o StrictHostKeyChecking=no`

---

## 11. Основные проблемы и их решения

| Проблема | Причина | Решение |
|----------|---------|---------|
| `error: src refspec main does not match any` | Нет коммитов в репозитории | `git init && git add . && git commit` |
| `Duplicate provider configuration` | Дублирование провайдеров в `main.tf` и `providers.tf` | Удалить из `main.tf`, оставить только в `providers.tf` |
| `VpcLimitExceeded` | Превышен лимит VPC в eu-west-3 | Сменить регион на eu-central-1 |
| `InvalidKeyPair.NotFound` | Неверный SSH ключ | Обновить `key_name` на `alex-frankfurt-key` |
| `14 to destroy` в terraform plan | Неправильный state (от старого проекта) | Обновить backend.tf с новым ключом state |
| Ansible не подключается к private hosts | Host key verification failed | Добавить `-o StrictHostKeyChecking=no` в ProxyCommand |
| Result app: "Waiting for db" | Отсутствуют переменные `PG_HOST`, `PG_USER` и т.д. | Добавить переменные в docker-compose.deploy.yml |
| Result app: connection timeout | SSL сертификат PostgreSQL не проходит проверку | Добавить `NODE_TLS_REJECT_UNAUTHORIZED: "0"` |
| Всегда показывает "2 votes" | Это правильное поведение - один браузер = один голос | Голосовать из разных браузеров/устройств |

---

## 12. Следующие шаги (опционально)

1. **Настроить SSL для ALB:**
   - Получить сертификат в AWS Certificate Manager
   - Добавить HTTPS listener к ALB
   - Настроить редирект с HTTP на HTTPS

2. **Настроить мониторинг:**
   - CloudWatch Logs для контейнеров
   - CloudWatch Alarms для health checks
   - CloudWatch Dashboards для метрик

3. **Настроить CI/CD:**
   - GitHub Actions для автоматической сборки образов
   - Автоматический деплой при push в main

4. **Улучшить безопасность:**
   - Использовать AWS Secrets Manager для паролей
   - Ограничить Security Groups по IP
   - Включить шифрование RDS и ElastiCache

5. **Настроить автомасштабирование:**
   - Auto Scaling Group для frontend инстансов
   - Target tracking policy по CPU/Memory

---

## Ресурсы

- **Docker Hub:** https://hub.docker.com/u/u745
- **Terraform State:** s3://lwinux-tfstate-1631b374/v2-ha-voting-app/
- **AWS Region:** eu-central-1 (Frankfurt)
- **SSH Key:** alex-frankfurt-key

---

**Конец конспекта**
