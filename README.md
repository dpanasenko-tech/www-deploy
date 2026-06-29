# www-deploy — скрипт деплоя лендингов

Универсальный скрипт для управления статическими лендингами на VPS (Hetzner).
Поддерживает деплой в dev и prod окружения, откат версий и просмотр статуса.

---

## Расположение

```
~/projects/www-deploy/
├── deploy.sh   ← скрипт
└── README.md   ← эта документация
```

---

## Структура каждого лендинга

```
/root/projects/{landing}/
├── dev/                    ← рабочая директория (мгновенно видна на dev-сайте)
├── repo/html/              ← git-репозиторий (источник истины)
├── releases/
│   ├── v2026-05-12-1/html/
│   └── v2026-06-29-1/html/ ← снапшоты продовых релизов
└── prod -> releases/v...   ← симлинк; Caddy читает prod/html
```

**Dev** обновляется мгновенно при изменении файлов.  
**Prod** переключается только через команду `prod` — атомарно, без простоя.

---

## Окружения

| Лендинг       | Dev                              | Prod                        |
|---------------|----------------------------------|-----------------------------|
| aboost-landing | https://dev.aboost.tech          | https://aboost.tech         |
| medio          | https://dev.dpanasenko.tech/medio | https://dpanasenko.tech/medio |

Dev-среды защищены Basic Auth (логин: `pde87@yandex.ru`).

---

## Команды

```bash
# Посмотреть доступные лендинги
~/projects/www-deploy/deploy.sh --list

# Синхронизировать repo/html/ → dev/ (для проверки перед прод-деплоем)
~/projects/www-deploy/deploy.sh <landing> dev

# Создать новый релиз и переключить прод
~/projects/www-deploy/deploy.sh <landing> prod

# Показать текущую прод-версию и список релизов
~/projects/www-deploy/deploy.sh <landing> status

# Откат на предыдущую версию (автоматически)
~/projects/www-deploy/deploy.sh <landing> rollback

# Откат на конкретную версию
~/projects/www-deploy/deploy.sh <landing> rollback v2026-05-12-4
```

---

## Рабочий процесс

### 1. Добавить/изменить файлы

Файлы редактируются в `repo/html/` (git-репозиторий лендинга).  
Изменения сначала попадают в dev, потом в прод.

### 2. Развернуть в dev

```bash
~/projects/www-deploy/deploy.sh aboost-landing dev
```

Скрипт синхронизирует `repo/html/` → `dev/` с полным удалением лишних файлов (`--delete`).  
Сайт обновляется мгновенно — перезагрузка Caddy не нужна.

### 3. Проверить на dev-сайте

Открыть https://dev.aboost.tech (Basic Auth) и убедиться, что всё корректно.

### 4. Развернуть в прод

```bash
~/projects/www-deploy/deploy.sh aboost-landing prod
```

Скрипт:
1. Создаёт директорию `releases/vYYYY-MM-DD-N/html/`
2. Копирует туда `repo/html/` через `rsync --checksum`
3. Атомарно переключает симлинк `prod` → новый релиз
4. Перезагрузка Caddy не требуется

### 5. Git-операции (вручную, при необходимости)

Скрипт намеренно не делает git commit/push — это независимая операция:

```bash
cd /root/projects/aboost-landing/repo
git add -A
git commit -m "Release v2026-06-29-1"
git push origin main
git tag v2026-06-29-1 && git push origin v2026-06-29-1
```

---

## Откат

```bash
# Показать версии и откатить на одну назад
~/projects/www-deploy/deploy.sh aboost-landing rollback

# Или сразу указать версию
~/projects/www-deploy/deploy.sh aboost-landing rollback v2026-05-12-4
```

Откат атомарен — сайт переключается мгновенно без простоя.

---

## Добавление нового лендинга

1. Создать структуру директорий:
   ```bash
   mkdir -p /root/projects/{landing}/{dev,repo/html,releases}
   ```
2. Добавить в Caddy-конфиг (`/root/n8n/caddy-addon/landings.conf`) блоки для нового домена
3. Скрипт автоматически определит новый лендинг через `--list`

---

## Конфигурация сервера

| Компонент | Расположение |
|-----------|-------------|
| Caddy конфиг | `/root/n8n/caddy-addon/landings.conf` |
| Docker Compose | `/root/n8n/docker-compose.yml` |
| Лендинги | `/root/projects/{landing}/` |
| Этот скрипт | `/root/projects/www-deploy/deploy.sh` |

**Bind mounts в Docker (Caddy видит лендинги как `/www/...`):**
```yaml
- /root/projects/aboost-landing:/www/aboost-landing:ro
- /root/projects/medio:/www/medio:ro
```
