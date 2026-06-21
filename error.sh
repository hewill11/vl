#!/bin/bash
set -euo pipefail

# Назначение: контролируемая поломка службы SSH, сбор ошибок (journalctl + /var/log), затем восстановление
# Билет / задание: нарушить работу службы, показать ошибки через journalctl и /var/log, объяснить сообщения
# ОС: Debian
# Основано на: тексте задания

if [ "$EUID" -ne 0 ]; then
  echo "Запусти от root"
  exit 1
fi

if ! systemctl list-unit-files | grep -q '^ssh\.service'; then
  echo "Служба ssh не найдена (openssh-server не установлен)"
  exit 1
fi

SVC="ssh"
CONF="/etc/ssh/sshd_config"
BACKUP="/root/sshd_config.bak.$(date +%s)"
REPORT="/root/service-break-report.txt"

# защита от блокировки: восстановить конфиг при любом выходе
restore() {
  if [ -f "$BACKUP" ]; then
    cp -f "$BACKUP" "$CONF"
    systemctl restart "$SVC" || true
  fi
}
trap restore EXIT

# 1) бэкап рабочего конфига
cp -a "$CONF" "$BACKUP"

# 2) внести заведомо ошибочную директиву (поломка)
echo "ThisIsBrokenOption yes" >> "$CONF"

# 3) собрать отчёт об ошибках
{
  echo "===== /usr/sbin/sshd -t (проверка конфигурации) ====="
  /usr/sbin/sshd -t 2>&1 || true
  echo
  echo "===== systemctl restart $SVC ====="
  systemctl restart "$SVC" 2>&1 || true
  echo
  echo "===== systemctl status $SVC ====="
  systemctl status "$SVC" --no-pager 2>&1 || true
  echo
  echo "===== journalctl -xeu $SVC (последние 30) ====="
  journalctl -xeu "$SVC" -n 30 --no-pager 2>&1 || true
  echo
  echo "===== /var/log/auth.log (последние 20) ====="
  tail -n 20 /var/log/auth.log 2>&1 || echo "auth.log отсутствует (нет rsyslog) — смотри journal выше"
} > "$REPORT"

cat >> "$REPORT" <<'EOF'

===== РАСШИФРОВКА ОШИБОК =====
"Bad configuration option: ThisIsBrokenOption" — sshd не знает такую директиву (несуществующий/опечатанный параметр).
"terminating, 1 bad configuration options" — из-за ошибки конфигурации sshd прекращает запуск.
"ssh.service: Control process exited, code=exited, status=255" — процесс запуска службы завершился с кодом ошибки.
"Failed to start ... Secure Shell server" — systemd не смог запустить юнит.
"ssh.service: Failed with result 'exit-code'" — итоговое состояние юнита: ошибка запуска.
EOF

# 4) восстановить рабочее состояние (также гарантирует trap)
cp -f "$BACKUP" "$CONF"
systemctl restart "$SVC"

echo "OK"

# ==============================
# ПРОВЕРКА РЕЗУЛЬТАТА
# ==============================
# cat /root/service-break-report.txt
# systemctl status ssh --no-pager        # после восстановления: active (running)
# /usr/sbin/sshd -t && echo "config OK"   # после восстановления — без ошибок
# journalctl -xeu ssh -n 50 --no-pager
# tail -n 50 /var/log/auth.log

# ==============================
# РУЧНОЕ ВЫПОЛНЕНИЕ ЗАДАНИЯ
# ==============================
# 1. cp -a /etc/ssh/sshd_config /root/sshd_config.bak
# 2. echo 'ThisIsBrokenOption yes' >> /etc/ssh/sshd_config
# 3. /usr/sbin/sshd -t                    # увидеть ошибку конфигурации
# 4. systemctl restart ssh                # служба не запустится
# 5. systemctl status ssh --no-pager
# 6. journalctl -xeu ssh -n 30 --no-pager
# 7. tail -n 20 /var/log/auth.log
# --- восстановление ---
# 8. cp -f /root/sshd_config.bak /etc/ssh/sshd_config
# 9. systemctl restart ssh

# ==============================
# ИЗМЕНЁННЫЕ ФАЙЛЫ
# ==============================
# /etc/ssh/sshd_config            (временно сломан, затем восстановлен из бэкапа)
# /root/sshd_config.bak.*         (бэкап рабочего конфига)
# /root/service-break-report.txt  (собранный отчёт об ошибках)