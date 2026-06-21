#!/bin/bash
set -euo pipefail

# Назначение: установка Ansible на управляющую машину + простой плейбук (пакет + правка конфига на клиенте)
# Билет / задание: установить Ansible, создать плейбук для установки пакета и изменения конфига на клиенте
# ОС: Debian
# Основано на: тексте задания

if [ "$EUID" -ne 0 ]; then
  echo "Запусти от root"
  exit 1
fi

export DEBIAN_FRONTEND=noninteractive

apt update
apt install -y ansible openssh-client

mkdir -p /etc/ansible

# SSH-ключ управляющей машины (для доступа к клиенту)
if [ ! -f /root/.ssh/id_ed25519 ]; then
  mkdir -p /root/.ssh
  chmod 700 /root/.ssh
  ssh-keygen -t ed25519 -N "" -f /root/.ssh/id_ed25519
fi

# --- inventory (ЗАМЕНИ CHANGE_ME на реальный адрес клиента) ---
cat > /etc/ansible/hosts <<'EOF'
[clients]
client ansible_host=CHANGE_ME ansible_user=root ansible_python_interpreter=/usr/bin/python3
EOF

# --- ansible.cfg ---
cat > /etc/ansible/ansible.cfg <<'EOF'
[defaults]
inventory = /etc/ansible/hosts
host_key_checking = False
deprecation_warnings = False
EOF

# --- плейбук ---
cat > /etc/ansible/playbook.yml <<'EOF'
---
- name: Установка пакета и изменение конфигурации на клиенте
  hosts: clients
  become: true
  vars:
    package_name: nginx
    config_file: /etc/nginx/nginx.conf
  tasks:
    - name: Установить пакет
      apt:
        name: "{{ package_name }}"
        state: present
        update_cache: true

    - name: Изменить параметр в конфигурационном файле
      lineinfile:
        path: "{{ config_file }}"
        regexp: '^\s*worker_processes'
        line: 'worker_processes 2;'
      notify: Перезапустить nginx

  handlers:
    - name: Перезапустить nginx
      service:
        name: nginx
        state: restarted
EOF

# проверка синтаксиса плейбука (без подключения к клиенту)
ansible-playbook --syntax-check /etc/ansible/playbook.yml

echo "OK"

# ==============================
# ПРОВЕРКА РЕЗУЛЬТАТА
# ==============================
# ansible --version
# cat /etc/ansible/hosts
# cat /etc/ansible/ansible.cfg
# cat /etc/ansible/playbook.yml
# ansible-playbook --syntax-check /etc/ansible/playbook.yml
# ansible all -m ping                              # после настройки SSH-доступа к клиенту
# ansible-playbook /etc/ansible/playbook.yml --check   # пробный прогон (dry-run)
# ansible-playbook /etc/ansible/playbook.yml           # реальный запуск
# на клиенте: dpkg -l | grep nginx ; grep worker_processes /etc/nginx/nginx.conf

# ==============================
# РУЧНОЕ ВЫПОЛНЕНИЕ ЗАДАНИЯ
# ==============================
# 1. apt update && apt install -y ansible
# 2. ssh-keygen -t ed25519                  # ключ на управляющей машине
# 3. ssh-copy-id root@<ip_клиента>          # скопировать ключ на клиента (нужен пароль клиента)
# 4. nano /etc/ansible/hosts                # вписать клиента вместо CHANGE_ME в [clients]
# 5. nano /etc/ansible/ansible.cfg
# 6. nano /etc/ansible/playbook.yml         # задать package_name и config_file
# 7. ansible all -m ping                    # проверка связи с клиентом
# 8. ansible-playbook /etc/ansible/playbook.yml

# ==============================
# ИЗМЕНЁННЫЕ ФАЙЛЫ
# ==============================
# /etc/ansible/hosts
# /etc/ansible/ansible.cfg
# /etc/ansible/playbook.yml
# /root/.ssh/id_ed25519 (+ .pub)   — если ключа не было