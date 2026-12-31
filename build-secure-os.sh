#!/usr/bin/env bash
# يبني ISO لنظام محمي مبني على Debian 13 (trixie)
# التشغيل داخل Debian 13:  sudo bash build-secure-os.sh
set -euo pipefail

[[ $EUID -eq 0 ]] || { echo "شغّل السكربت بـ sudo"; exit 1; }

apt-get update
apt-get install -y live-build

WORK="$PWD/myos"
mkdir -p "$WORK"
cd "$WORK"
lb clean --purge || true
rm -rf config

lb config \
  --distribution trixie \
  --archive-areas "main contrib non-free-firmware" \
  --binary-images iso-hybrid \
  --debian-installer live \
  --bootappend-live "boot=live components quiet splash apparmor=1 security=apparmor hostname=myos"

mkdir -p config/package-lists config/hooks/normal \
  config/includes.chroot/etc/sysctl.d \
  config/includes.chroot/etc/apt/apt.conf.d

# ===== البرامج (أضف أو احذف حسب رغبتك) =====
cat > config/package-lists/myos.list.chroot <<'EOF'
xfce4
xfce4-terminal
lightdm
network-manager-gnome
firefox-esr
sudo
ufw
gufw
apparmor
apparmor-utils
unattended-upgrades
cryptsetup
cryptsetup-initramfs
keepassxc
clamav
lynis
nmap
firmware-linux
firmware-iwlwifi
EOF

# ===== تقوية النواة والشبكة =====
cat > config/includes.chroot/etc/sysctl.d/99-hardening.conf <<'EOF'
kernel.kptr_restrict=2
kernel.dmesg_restrict=1
kernel.yama.ptrace_scope=1
kernel.unprivileged_bpf_disabled=1
fs.protected_hardlinks=1
fs.protected_symlinks=1
net.ipv4.tcp_syncookies=1
net.ipv4.conf.all.rp_filter=1
net.ipv4.conf.all.accept_redirects=0
net.ipv4.conf.all.send_redirects=0
net.ipv6.conf.all.accept_redirects=0
EOF

# ===== تحديثات أمنية تلقائية =====
cat > config/includes.chroot/etc/apt/apt.conf.d/20auto-upgrades <<'EOF'
APT::Periodic::Update-Package-Lists "1";
APT::Periodic::Unattended-Upgrade "1";
EOF

# ===== الجدار الناري والخدمات =====
cat > config/hooks/normal/0100-hardening.hook.chroot <<'EOF'
#!/bin/sh
set -e
# يمنع الاتصالات الواردة (الوضع الافتراضي في ufw) ويشغله عند الإقلاع
sed -i 's/^ENABLED=.*/ENABLED=yes/' /etc/ufw/ufw.conf
systemctl enable ufw apparmor
EOF
chmod +x config/hooks/normal/0100-hardening.hook.chroot

lb build

echo "تم. ملف النظام:"
ls -lh "$WORK"/*.iso
