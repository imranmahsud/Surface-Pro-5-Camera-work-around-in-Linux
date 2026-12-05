#!/bin/bash
set -euo pipefail

echo "=== Surface Pro 5 Camera Workaround Uninstaller ==="

# 1. Stop and disable systemd user service
if systemctl --user list-unit-files | grep -q "surface-camera-bridge.service"; then
    echo "[*] Stopping and disabling surface-camera-bridge.service..."
    systemctl --user stop surface-camera-bridge.service 2>/dev/null || true
    systemctl --user disable surface-camera-bridge.service 2>/dev/null || true
fi
rm -f "$HOME/.config/systemd/user/surface-camera-bridge.service"
systemctl --user daemon-reload

# 2. Remove Zoom wrapper
if [ -L /usr/local/bin/zoom ] && [ "$(readlink -f /usr/local/bin/zoom)" = "/usr/local/bin/zoom-surface" ]; then
    echo "[*] Removing /usr/local/bin/zoom symlink..."
    sudo rm -f /usr/local/bin/zoom
fi
if [ -f /usr/local/bin/zoom-surface ]; then
    echo "[*] Removing /usr/local/bin/zoom-surface..."
    sudo rm -f /usr/local/bin/zoom-surface
fi

# 3. Remove system configuration files
echo "[*] Removing modprobe, modules-load, and udev configurations..."
sudo rm -f /etc/modprobe.d/v4l2loopback.conf
sudo rm -f /etc/modules-load.d/v4l2loopback.conf
sudo rm -f /etc/modules-load.d/dw9719.conf
sudo rm -f /etc/udev/rules.d/99-v4l2loopback.rules

sudo udevadm control --reload-rules
sudo modprobe -r v4l2loopback 2>/dev/null || true

echo "=== Uninstall Complete ==="
