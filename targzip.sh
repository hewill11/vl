#!/bin/bash
set -euo pipefail

# Назначение: бэкап пользовательских данных (tar+gzip), восстановление, авто-бэкап с датой, проверка целостности
# Билет / задание: создать архив, восстановить в другую директорию, настроить авто-бэкап с датой, проверить целостность
# ОС: Debian
# Основано на: тексте задания

if [ "$EUID" -ne 0 ]; then
  echo "Запусти от root"
  exit 1
fi

export DEBIAN_FRONTEND=noninteractive

# --- параметры (при необходимости измени) ---
SRC="/home"            # пользовательские данные
BACKUP_DIR="/backup"   # куда складывать архивы
RESTORE_DIR="/restore" # куда восстанавливать

apt update
apt install -y tar gzip cron coreutils
systemctl enable --now cron

mkdir -p "$BACKUP_DIR" "$RESTORE_DIR"

# --- скрипт автоматического резервного копирования (с датой в имени) ---
cat > /usr/local/bin/backup.sh <<EOF
#!/bin/bash
set -euo pipefail

SRC="$SRC"
BACKUP_DIR="$BACKUP_DIR"
STAMP="\$(date +%Y-%m-%d_%H-%M-%S)"
ARCHIVE="\$BACKUP_DIR/home-\$STAMP.tar.gz"

mkdir -p "\$BACKUP_DIR"
tar -czf "\$ARCHIVE" -C "\$(dirname "\$SRC")" "\$(basename "\$SRC")"
sha256sum "\$ARCHIVE" > "\$ARCHIVE.sha256"
gzip -t "\$ARCHIVE"
logger -t backup "backup created: \$ARCHIVE"
EOF
chmod +x /usr/local/bin/backup.sh

# --- расписание: ежедневно в 02:00 ---
cat > /etc/cron.d/home-backup <<'EOF'
0 2 * * * root /usr/local/bin/backup.sh >> /var/log/backup.log 2>&1
EOF
chmod 644 /etc/cron.d/home-backup

# --- первичный бэкап ---
/usr/local/bin/backup.sh

# --- последний созданный архив ---
mapfile -t ARCHIVES < <(ls -1t "$BACKUP_DIR"/home-*.tar.gz)
LATEST="${ARCHIVES[0]}"

# --- проверка целостности ---
gzip -t "$LATEST"
sha256sum -c "$LATEST.sha256"

# --- восстановление в другую директорию ---
tar -xzf "$LATEST" -C "$RESTORE_DIR"

echo "OK"

# ==============================
# ПРОВЕРКА РЕЗУЛЬТАТА
# ==============================
# ls -lh /backup/
# gzip -t /backup/home-*.tar.gz                  # проверка целостности gzip-потока
# sha256sum -c /backup/home-*.tar.gz.sha256       # проверка контрольной суммы
# tar -tzf /backup/home-*.tar.gz | head           # содержимое архива
# ls -lR /restore/ | head                         # восстановленные данные
# cat /etc/cron.d/home-backup
# systemctl status cron --no-pager
# /usr/local/bin/backup.sh && echo OK             # ручной запуск авто-скрипта
# tail /var/log/backup.log

# ==============================
# РУЧНОЕ ВЫПОЛНЕНИЕ ЗАДАНИЯ
# ==============================
# 1. mkdir -p /backup /restore
# 2. tar -czf /backup/home-$(date +%Y-%m-%d).tar.gz -C / home   # создать архив (tar+gzip)
# 3. gzip -t /backup/home-*.tar.gz                              # проверка целостности
# 4. tar -tzf /backup/home-*.tar.gz                             # просмотр содержимого
# 5. tar -xzf /backup/home-*.tar.gz -C /restore                 # восстановление в другую директорию
# 6. nano /usr/local/bin/backup.sh ; chmod +x /usr/local/bin/backup.sh
# 7. nano /etc/cron.d/home-backup    # 0 2 * * * root /usr/local/bin/backup.sh
# 8. systemctl enable --now cron

# ==============================
# ИЗМЕНЁННЫЕ ФАЙЛЫ
# ==============================
# /usr/local/bin/backup.sh
# /etc/cron.d/home-backup
# /backup/home-<дата>.tar.gz (+ .sha256)
# /restore/home/...  (восстановленные данные)
# /var/log/backup.log