#!/bin/bash
set -euo pipefail

# Назначение: служба nftables — таблица filter, цепочки input/forward/output
# Билет / задание: разрешить SSH и HTTP на eth0, заблокировать прочий вход, разрешить весь выход
# ОС: Debian
# Основано на: тексте задания

if [ "$EUID" -ne 0 ]; then
  echo "Запусти от root"
  exit 1
fi

export DEBIAN_FRONTEND=noninteractive
apt update
apt install -y nftables telnet netcat-openbsd

cat > /etc/nftables.conf <<'EOF'
#!/usr/sbin/nft -f

flush ruleset

table inet filter {
    chain input {
        type filter hook input priority 0; policy drop;

        iif "lo" accept
        ct state established,related accept

        iif "eth0" tcp dport { 22, 80 } accept
    }

    chain forward {
        type filter hook forward priority 0; policy drop;
    }

    chain output {
        type filter hook output priority 0; policy accept;
    }
}
EOF

nft -c -f /etc/nftables.conf
systemctl enable --now nftables
nft -f /etc/nftables.conf

echo "OK"

# ==============================
# ПРОВЕРКА РЕЗУЛЬТАТА
# ==============================
# nft list ruleset
# nft list table inet filter
# systemctl status nftables --no-pager
# ping -c 4 8.8.8.8                 # исходящий трафик и ответы должны работать
# telnet localhost 22              # SSH-порт должен отвечать
# telnet localhost 80              # HTTP-порт (если веб-сервер запущен)
# nc -zv localhost 22
# nc -zv localhost 80
# с другой машины: nc -zv <ip_eth0> 22     # должно быть открыто
# с другой машины: nc -zv <ip_eth0> 3306   # должно блокироваться (drop)

# ==============================
# РУЧНОЕ ВЫПОЛНЕНИЕ ЗАДАНИЯ
# ==============================
# 1. apt update
# 2. apt install -y nftables telnet netcat-openbsd
# 3. nano /etc/nftables.conf      # внести ruleset (table inet filter { input/forward/output })
# 4. nft -c -f /etc/nftables.conf # проверка синтаксиса
# 5. systemctl enable --now nftables
# 6. nft -f /etc/nftables.conf    # применить правила
# 7. nft list ruleset             # убедиться, что правила загружены

# ==============================
# ИЗМЕНЁННЫЕ ФАЙЛЫ
# ==============================
# /etc/nftables.conf