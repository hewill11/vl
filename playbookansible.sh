#!/bin/bash
set -euo pipefail

# Назначение: Ansible-плейбук для создания/удаления пользователей и групп на управляющей машине + проверка
# Билет / задание: написать плейбук для создания и удаления пользователей и групп на управляющей машине, проверить результат
# ОС: Debian
# Основано на: тексте задания

if [ "$EUID" -ne 0 ]; then
  echo "Запусти от root"
  exit 1
fi

export DEBIAN_FRONTEND=noninteractive

apt update
apt install -y ansible sudo

mkdir -p /etc/ansible

cat > /etc/ansible/playbook-users.yml <<'EOF'
---
- name: Создание и удаление пользователей и групп на управляющей машине
  hosts: localhost
  connection: local
  become: true
  vars:
    groups_present:
      - developers
      - testers
    users_present:
      - { name: user1, group: developers }
      - { name: user2, group: testers }
    users_absent:
      - olduser
    groups_absent:
      - oldgroup

  tasks:
    - name: Создать группы
      ansible.builtin.group:
        name: "{{ item }}"
        state: present
      loop: "{{ groups_present }}"

    - name: Создать пользователей
      ansible.builtin.user:
        name: "{{ item.name }}"
        group: "{{ item.group }}"
        shell: /bin/bash
        create_home: true
        state: present
      loop: "{{ users_present }}"

    - name: Удалить пользователей
      ansible.builtin.user:
        name: "{{ item }}"
        state: absent
        remove: true
      loop: "{{ users_absent }}"

    - name: Удалить группы
      ansible.builtin.group:
        name: "{{ item }}"
        state: absent
      loop: "{{ groups_absent }}"
EOF

ansible-playbook --syntax-check /etc/ansible/playbook-users.yml
ansible-playbook -i "localhost," /etc/ansible/playbook-users.yml

echo "OK"

# ==============================
# ПРОВЕРКА РЕЗУЛЬТАТА
# ==============================
# ansible-playbook --syntax-check /etc/ansible/playbook-users.yml
# id user1
# id user2
# getent group developers
# getent group testers
# getent passwd user1
# id olduser               # ожидается: «no such user» (удалён/отсутствует)
# getent group oldgroup    # пусто (удалена/отсутствует)
# ansible-playbook -i "localhost," /etc/ansible/playbook-users.yml --check   # идемпотентность

# ==============================
# РУЧНОЕ ВЫПОЛНЕНИЕ ЗАДАНИЯ
# ==============================
# 1. apt update && apt install -y ansible sudo
# 2. nano /etc/ansible/playbook-users.yml
# 3. ansible-playbook --syntax-check /etc/ansible/playbook-users.yml
# 4. ansible-playbook -i "localhost," /etc/ansible/playbook-users.yml
# 5. id user1 ; getent group developers
# --- то же вручную без Ansible (для сравнения) ---
# groupadd developers ; groupadd testers
# useradd -m -g developers -s /bin/bash user1
# useradd -m -g testers   -s /bin/bash user2
# userdel -r olduser
# groupdel oldgroup

# ==============================
# ИЗМЕНЁННЫЕ ФАЙЛЫ
# ==============================
# /etc/ansible/playbook-users.yml
# /etc/passwd, /etc/shadow, /etc/group, /etc/gshadow   (системные базы учётных записей)
# /home/user1, /home/user2                              (домашние каталоги созданных пользователей)
# созданы: группы developers, testers; пользователи user1, user2
# удалены (если были): пользователь olduser, группа oldgroup