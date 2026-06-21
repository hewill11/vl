#!/bin/bash
set -euo pipefail

# Назначение: пользователи/группы + ограничение команд по группам через sudoers + проверка доступа
# Билет / задание: создать пользователей и группы, через sudoers ограничить команды для каждой группы, проверить доступные действия
# ОС: Debian
# Основано на: тексте задания

if [ "$EUID" -ne 0 ]; then
  echo "Запусти от root"
  exit 1
fi

export DEBIAN_FRONTEND=noninteractive
apt update
apt install -y sudo

# --- группы ---
groupadd -f svcops
groupadd -f netops
groupadd -f useradmins

# --- пользователи (если ещё нет) ---
id -u ivan  >/dev/null 2>&1 || useradd -m -s /bin/bash ivan
id -u petr  >/dev/null 2>&1 || useradd -m -s /bin/bash petr
id -u maria >/dev/null 2>&1 || useradd -m -s /bin/bash maria
id -u guest >/dev/null 2>&1 || useradd -m -s /bin/bash guest

# --- членство в группах (идемпотентно) ---
usermod -aG svcops     ivan
usermod -aG netops     petr
usermod -aG useradmins maria

# --- пароли (для опционального интерактивного теста) ---
echo 'ivan:P@ssw0rd'  | chpasswd
echo 'petr:P@ssw0rd'  | chpasswd
echo 'maria:P@ssw0rd' | chpasswd
echo 'guest:P@ssw0rd' | chpasswd

# --- безопасная установка sudoers-файла (валидация до выкладки) ---
install_sudoers() {
  local name="$1" content="$2"
  printf '%s\n' "$content" > "/tmp/$name"
  visudo -cf "/tmp/$name"
  install -m 0440 -o root -g root "/tmp/$name" "/etc/sudoers.d/$name"
  rm -f "/tmp/$name"
}

install_sudoers svcops 'Cmnd_Alias SVCOPS_CMDS = /usr/bin/systemctl restart nginx, /usr/bin/systemctl status nginx, /usr/bin/systemctl restart ssh, /usr/bin/systemctl status ssh
%svcops ALL=(root) SVCOPS_CMDS'

install_sudoers netops 'Cmnd_Alias NETOPS_CMDS = /usr/sbin/ip, /usr/bin/systemctl restart networking, /usr/bin/ping
%netops ALL=(root) NETOPS_CMDS'

install_sudoers useradmins 'Cmnd_Alias USERADM_CMDS = /usr/sbin/useradd, /usr/sbin/usermod, /usr/sbin/userdel, /usr/bin/passwd
%useradmins ALL=(root) USERADM_CMDS'

# финальная проверка всей конфигурации sudo
visudo -c >/dev/null

echo "OK"

# ==============================
# ПРОВЕРКА РЕЗУЛЬТАТА
# ==============================
# sudo -l -U ivan        # доступны только команды SVCOPS_CMDS
# sudo -l -U petr        # доступны только NETOPS_CMDS
# sudo -l -U maria       # доступны только USERADM_CMDS
# sudo -l -U guest       # "not allowed to run sudo" — прав нет
# getent group svcops netops useradmins
# id ivan ; id petr ; id maria ; id guest
# cat /etc/sudoers.d/svcops
# ls -l /etc/sudoers.d/
# visudo -c
# --- реальная проверка выполнения (введёт пароль пользователя) ---
# su - ivan  -c 'sudo systemctl status nginx'        # разрешено
# su - ivan  -c 'sudo useradd test'                  # ДОЛЖНО быть запрещено
# su - maria -c 'sudo useradd test1 && sudo userdel -r test1'  # разрешено

# ==============================
# РУЧНОЕ ВЫПОЛНЕНИЕ ЗАДАНИЯ
# ==============================
# 1. apt install -y sudo
# 2. groupadd svcops ; groupadd netops ; groupadd useradmins
# 3. useradd -m ivan ; usermod -aG svcops ivan        (аналогично petr/netops, maria/useradmins, guest без группы)
# 4. visudo -f /etc/sudoers.d/svcops                  # Cmnd_Alias SVCOPS_CMDS = ... ; %svcops ALL=(root) SVCOPS_CMDS
# 5. (то же для netops и useradmins)                  # visudo сам ставит права 0440
# 6. visudo -c                                        # проверить синтаксис
# 7. sudo -l -U ivan                                  # проверить доступные команды

# ==============================
# ИЗМЕНЁННЫЕ ФАЙЛЫ
# ==============================
# /etc/sudoers.d/svcops
# /etc/sudoers.d/netops
# /etc/sudoers.d/useradmins
# /etc/passwd, /etc/shadow, /etc/group, /etc/gshadow
# /home/ivan, /home/petr, /home/maria, /home/guest