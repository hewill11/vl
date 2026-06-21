#!/bin/bash
set -euo pipefail

# Назначение: пользователи/группы, права на каталог (rwx группе, r остальным), umask и ACL, проверка доступа
# Билет / задание: создать пользователей и группы, настроить права (rwx группе, чтение остальным), применить маски и ACL, проверить доступ
# ОС: Debian
# Основано на: тексте задания

if [ "$EUID" -ne 0 ]; then
  echo "Запусти от root"
  exit 1
fi

export DEBIAN_FRONTEND=noninteractive
apt update
apt install -y acl sudo

PROJDIR="/srv/project"

# --- группы ---
groupadd -f project
groupadd -f viewers

# --- пользователи (создаём, если ещё нет) ---
id -u alice >/dev/null 2>&1 || useradd -m -s /bin/bash -g project alice
id -u bob   >/dev/null 2>&1 || useradd -m -s /bin/bash -g project bob
id -u dave  >/dev/null 2>&1 || useradd -m -s /bin/bash -g viewers dave
id -u carol >/dev/null 2>&1 || useradd -m -s /bin/bash carol

# --- каталог и базовые права ---
mkdir -p "$PROJDIR"
chown root:project "$PROJDIR"
chmod 2774 "$PROJDIR"        # setgid + u=rwx, g=rwx, o=r--

# --- umask для совместной работы ---
cat > /etc/profile.d/umask-collab.sh <<'EOF'
umask 002
EOF
chmod 644 /etc/profile.d/umask-collab.sh

# --- ACL: расширенные права ---
setfacl -m u:carol:rwx "$PROJDIR"       # индивидуальный доступ
setfacl -m g:viewers:rx "$PROJDIR"      # групповой доступ на чтение
setfacl -m m::rwx "$PROJDIR"            # ACL-маска
# наследование для новых файлов (default ACL)
setfacl -d -m g:project:rwx "$PROJDIR"
setfacl -d -m u:carol:rwx "$PROJDIR"
setfacl -d -m g:viewers:rx "$PROJDIR"
setfacl -d -m o::r "$PROJDIR"

# --- демонстрационные файлы (umask 002 -> 664, группа наследуется setgid) ---
umask 002
echo "demo" > "$PROJDIR/report.txt"
echo "demo" > "$PROJDIR/notes.txt"

echo "OK"

# ==============================
# ПРОВЕРКА РЕЗУЛЬТАТА
# ==============================
# ls -ld /srv/project
# ls -l /srv/project
# getfacl /srv/project
# getfacl /srv/project/report.txt
# id alice ; groups alice
# id carol ; id dave
# namei -l /srv/project/report.txt
# cat /etc/profile.d/umask-collab.sh
# --- кто имеет доступ (запуск от имени пользователей) ---
# sudo -u alice bash -c 'echo t > /srv/project/a.txt && echo "alice: запись OK (член project)"'
# sudo -u bob   test -w /srv/project && echo "bob: запись разрешена"
# sudo -u carol bash -c 'echo t > /srv/project/c.txt && echo "carol: запись OK (через ACL)"'
# sudo -u dave  bash -c 'cd /srv/project && cat report.txt >/dev/null && echo "dave: чтение OK (ACL viewers)"'
# sudo -u dave  bash -c 'echo t > /srv/project/d.txt' || echo "dave: запись запрещена (ожидаемо)"

# ==============================
# РУЧНОЕ ВЫПОЛНЕНИЕ ЗАДАНИЯ
# ==============================
# 1. apt install -y acl sudo
# 2. groupadd project ; groupadd viewers
# 3. useradd -m -g project alice ; useradd -m -g project bob ; useradd -m -g viewers dave ; useradd -m carol
# 4. mkdir -p /srv/project ; chown root:project /srv/project ; chmod 2774 /srv/project
# 5. echo 'umask 002' > /etc/profile.d/umask-collab.sh
# 6. setfacl -m u:carol:rwx /srv/project
# 7. setfacl -m g:viewers:rx /srv/project
# 8. setfacl -m m::rwx /srv/project
# 9. setfacl -d -m g:project:rwx -m u:carol:rwx -m g:viewers:rx -m o::r /srv/project
# 10. getfacl /srv/project

# ==============================
# ИЗМЕНЁННЫЕ ФАЙЛЫ
# ==============================
# /srv/project  (права, группа, ACL) + /srv/project/report.txt, /srv/project/notes.txt
# /etc/profile.d/umask-collab.sh
# /etc/passwd, /etc/shadow, /etc/group, /etc/gshadow
# /home/alice, /home/bob, /home/dave, /home/carol