# Развёртывание FoodCheck AI на VPS (GHCR + Docker Compose)

Схема: один домен, HTTPS через Caddy (Let's Encrypt).

```
Интернет ──443/80──▶ caddy ──/api/v1/*──▶ backend (Go, :8080) ──▶ db (PostgreSQL 17, том pgdata)
                         └──всё остальное──▶ frontend (Next.js, :3000)
```

Наружу открыт только Caddy (80/443). PostgreSQL, backend и frontend доступны только
внутри Docker-сети. Данные PostgreSQL лежат в именованном томе `pgdata`, сертификаты —
в томе `caddy_data`.

> Фактический деплой ещё не выполнялся: нужны параметры VPS (IP, SSH-доступ, домен).

## 1. Что нужно заранее

- VPS с Ubuntu 22.04/24.04 (или другой Linux), 1 vCPU / 1 ГБ RAM достаточно.
- Домен (или поддомен), у которого A-запись (и AAAA, если есть IPv6) указывает на IP VPS.
- Открытые порты 80 и 443 (TCP) и 443/UDP (HTTP/3) в файрволе провайдера и `ufw`.
- Репозиторий на GitHub с этим кодом. После пуша в `main` workflow
  `.github/workflows/publish.yml` публикует образы:
  - `ghcr.io/<owner>/foodcheck-backend:latest` и `:sha-<коммит>`
  - `ghcr.io/<owner>/foodcheck-frontend:latest` и `:sha-<коммит>`

## 2. Доступ к образам GHCR

Новые пакеты GHCR по умолчанию приватные. Два варианта:

- **Сделать пакеты публичными**: GitHub → Profile/Organization → Packages →
  `foodcheck-backend` → Package settings → Change visibility → Public (то же для frontend).
- **Или войти на VPS** токеном с правом `read:packages`
  (GitHub → Settings → Developer settings → Personal access tokens):

  ```bash
  echo "<TOKEN>" | docker login ghcr.io -u <github-user> --password-stdin
  ```

## 3. Установка Docker на VPS

```bash
curl -fsSL https://get.docker.com | sh
sudo usermod -aG docker $USER   # перелогиньтесь после этого
docker compose version          # должен быть Compose v2
```

## 4. Файлы на сервере

На сервер нужны только три файла из папки `deployment/`:

```bash
sudo mkdir -p /opt/foodcheck && sudo chown $USER /opt/foodcheck
# с вашей машины:
scp deployment/compose.yml deployment/Caddyfile deployment/.env.example user@VPS:/opt/foodcheck/
# на VPS:
cd /opt/foodcheck
cp .env.example .env
nano .env
```

Заполните `.env`:

| Переменная | Пример | Назначение |
|---|---|---|
| `DOMAIN` | `foodcheck.example.kz` | домен сайта; Caddy получит для него сертификат |
| `GHCR_OWNER` | `myuser` | владелец репозитория на GitHub, строчными буквами |
| `IMAGE_TAG` | `latest` или `sha-1a2b3c4` | какую сборку запускать |
| `POSTGRES_PASSWORD` | `openssl rand -base64 24` | пароль БД (обязателен) |
| `SCANNER_MODEL_URL` | `/models/prototype/` | папка модели внутри frontend |
| `SCANNER_CONFIDENCE_THRESHOLD` | `0.7` | порог уверенности сканера |

## 5. Запуск

```bash
cd /opt/foodcheck
docker compose pull
docker compose up -d
docker compose ps            # все сервисы healthy
docker compose logs -f caddy # видно получение сертификата
```

При первом старте backend сам применит SQL-миграции и наполнит каталог
(повторные старты дублей не создают).

Проверка:

```bash
curl -s https://$DOMAIN/api/v1/products | head -c 300
curl -sI https://$DOMAIN/ | head -1
docker compose exec backend /app/server -healthcheck && echo healthz OK
```

Откройте `https://<домен>/scanner` на телефоне: камера работает только по HTTPS.

## 6. Обновление и откат

```bash
cd /opt/foodcheck
docker compose pull && docker compose up -d     # новая версия из main
# откат на конкретную сборку:
sed -i 's/^IMAGE_TAG=.*/IMAGE_TAG=sha-1a2b3c4/' .env && docker compose up -d
```

## 7. Резервная копия базы

Каталог восстанавливается из миграций и seed, но резервная копия не помешает:

```bash
docker compose exec -T db pg_dump -U foodcheck foodcheck | gzip > foodcheck-$(date +%F).sql.gz
# восстановление в пустую базу:
gunzip -c foodcheck-2026-12-08.sql.gz | docker compose exec -T db psql -U foodcheck foodcheck
```

## 8. Частые проблемы

- **Сертификат не выдаётся** — проверьте DNS (`dig +short $DOMAIN`), открыты ли 80/443,
  не занят ли порт 80 другим веб-сервером (`sudo ss -ltnp | grep ':80 '`).
- **`denied` при `docker compose pull`** — пакеты GHCR приватные: шаг 2.
- **Камера не включается на телефоне** — сайт открыт не по HTTPS или браузеру запрещён
  доступ к камере (настройки сайта в браузере).
