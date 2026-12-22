#!/usr/bin/env bash
# Siet SSH: chi dang nhap bang khoa, cam root. Chi ap dung khi da co khoa cong khai.
set -euo pipefail
cd "$(dirname "$0")"
if [ ! -s "$HOME/.ssh/authorized_keys" ]; then
  echo "CHUA co ~/.ssh/authorized_keys. Lam buoc tao va chep khoa tu may that truoc, neu khong se bi khoa ngoai."
  exit 1
fi
sudo cp ssh/10-minishop.conf /etc/ssh/sshd_config.d/10-minishop.conf
sudo sshd -t                               # kiem tra cau hinh; loi thi dung o day
sudo systemctl reload-or-restart ssh
echo "Da ap dung. Giu phien nay, mo phien SSH moi bang khoa de kiem tra truoc khi dong."
sudo sshd -T | grep -Ei '^(permitrootlogin|passwordauthentication|allowtcpforwarding|maxauthtries) '
