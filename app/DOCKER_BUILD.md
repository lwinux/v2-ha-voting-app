# Docker Images Build & Push - u745

## Быстрый старт

```bash
cd /home/vmadmin/WORK/lwinux/lwinux_projects/v2-ha-voting-app/app

# Сборка и пуш всех образов
./build-and-push.sh

# Или с версией
./build-and-push.sh v1.0.0
```

## Ручная сборка

### 1. Логин в Docker Hub

```bash
docker login
# Username: u745
# Password: [ваш пароль]
```

### 2. Сборка образов

```bash
# Vote app
docker build -t u745/vote-image:latest ./vote/

# Result app
docker build -t u745/result-image:latest ./result/

# Worker app
docker build -t u745/worker-image:latest ./worker/
```

### 3. Push в Docker Hub

```bash
docker push u745/vote-image:latest
docker push u745/result-image:latest
docker push u745/worker-image:latest
```

## После пуша - обновить на серверах

### Вариант 1: Обновить docker-compose.deploy.yml

Заменить образы на:
```yaml
vote: u745/vote-image:latest
result: u745/result-image:latest
worker: u745/worker-image:latest
```

### Вариант 2: Использовать новый файл

```bash
# Скопировать новый compose file
cp docker-compose.deploy-u745.yml docker-compose.deploy.yml

# Задеплоить через Ansible
cd ../infra/ansible
ansible-playbook playbook/02_run_containers.yml
```

## Проверка образов в Docker Hub

```bash
# Список образов
docker search u745

# Или через браузер
https://hub.docker.com/u/u745/
```
