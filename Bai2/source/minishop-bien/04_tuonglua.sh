#!/usr/bin/env bash
# Ap dung tuong lua may chu (firewall/minishop-host.nft) co HEN GIO HOAN TAC:
# neu khong xac nhan trong 60 giay (vi du da tu khoa minh khoi SSH), bang luat
# duoc tra ve trang thai TRUOC khi ap dung (khoi phuc ban cu, hoac go neu truoc do chua co).
# Hen gio chay bang systemd (systemd-run), doc lap voi phien SSH: mat phien van chay.
# Day la co che minh hoa cho may ao lab; van phai co duong vao console du phong.
#   bash 04_tuonglua.sh        ap dung
#   bash 04_tuonglua.sh go     go bang luat
set -euo pipefail
cd "$(dirname "$0")"
RULES=firewall/minishop-host.nft
TABLE="inet minishop_host"
UNIT=minishop-fw-hoantac
BACKUP=/root/minishop-fw-truoc.nft      # trang thai truoc khi ap dung (chi root doc)
NFT=$(command -v nft || echo /usr/sbin/nft)

if [ "${1:-}" = "go" ]; then
  sudo systemctl stop "$UNIT.timer" 2>/dev/null || true
  sudo nft delete table $TABLE 2>/dev/null || true
  echo "Da go bang $TABLE."; exit 0
fi

sudo nft -c -f "$RULES"                     # kiem tra cu phap truoc

# 1) Luu trang thai truoc khi doi: ban cu cua bang (neu co), de hoan tac la KHOI PHUC chu khong chi xoa.
if sudo nft list table $TABLE >/dev/null 2>&1; then
  sudo sh -c "nft list table $TABLE > $BACKUP"
  HOANTAC="$NFT delete table $TABLE; $NFT -f $BACKUP"
  echo "Da luu bang cu vao $BACKUP."
else
  HOANTAC="$NFT delete table $TABLE"
fi

# 2) Hen gio hoan tac TRUOC khi nap luat moi (systemd timer, khong phu thuoc phien SSH hay sudo cua phien).
sudo systemctl stop "$UNIT.timer" 2>/dev/null || true
sudo systemd-run --quiet --unit="$UNIT" --on-active=60 /bin/sh -c "$HOANTAC"
echo "Da hen gio hoan tac sau 60 giay (sudo systemctl list-timers $UNIT.timer)."

# 3) Nap luat moi.
sudo nft -f "$RULES"
echo "Da ap dung. Luat hien tai:"
sudo nft list table $TABLE

echo
echo "Mo MOT phien SSH MOI tu may that de chac chan van vao duoc."
read -r -t 55 -p "Neu vao duoc, go 'ok' trong 55 giay de giu luat: " ans || true
if [ "${ans:-}" = "ok" ]; then
  sudo systemctl stop "$UNIT.timer"
  echo "Da huy hen gio, giu tuong lua (chi den khi khoi dong lai may ao)."
else
  echo "Khong xac nhan: hen gio se hoan tac. Kiem tra sau 60 giay: sudo nft list tables"
fi
