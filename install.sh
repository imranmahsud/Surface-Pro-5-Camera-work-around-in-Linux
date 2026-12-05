#!/bin/bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

echo "=== Surface Pro 5 Camera Workaround Installer ==="
echo

# 1. Check for linux-surface kernel
KERNEL_REL="$(uname -r)"
if [[ "$KERNEL_REL" != *surface* ]]; then
    echo "[WARNING] Current kernel ($KERNEL_REL) does not appear to be a linux-surface kernel."
    echo "          Surface Pro 5 IPU3 cameras require the linux-surface kernel."
    echo "          See README.md for linux-surface installation instructions."
    echo
fi

# 2. Optionally install APT dependencies on Debian/Ubuntu
if command -v apt-get >/dev/null 2>&1; then
    read -r -p "Install required APT packages (v4l2loopback, libcamera, pipewire, gstreamer)? [Y/n] " INSTALL_DEPS
    INSTALL_DEPS="${INSTALL_DEPS:-Y}"
    if [[ "$INSTALL_DEPS" =~ ^[Yy]$ ]]; then
        echo "[*] Updating apt cache and installing dependencies..."
        sudo apt-get update
        grep -vE '^\s*(#|$)' "$REPO_DIR/dependencies/debian-ubuntu-packages.txt" | xargs sudo apt-get install -y
    fi
else
    echo "[INFO] apt-get not found. Please ensure all dependencies in README.md are installed."
fi

# 3. Install kernel module & udev configs
echo "[*] Installing modprobe, modules-load, and udev configurations (requires sudo)..."
sudo install -Dm644 "$REPO_DIR/config/modprobe.d/v4l2loopback.conf" /etc/modprobe.d/v4l2loopback.conf
sudo install -Dm644 "$REPO_DIR/config/modules-load.d/v4l2loopback.conf" /etc/modules-load.d/v4l2loopback.conf
sudo install -Dm644 "$REPO_DIR/config/modules-load.d/dw9719.conf" /etc/modules-load.d/dw9719.conf
sudo install -Dm644 "$REPO_DIR/config/udev/99-v4l2loopback.rules" /etc/udev/rules.d/99-v4l2loopback.rules

# 4. Reload udev and load kernel modules
echo "[*] Reloading udev rules and loading kernel modules..."
sudo udevadm control --reload-rules
sudo modprobe dw9719 || true
sudo modprobe -r v4l2loopback 2>/dev/null || true
sudo modprobe v4l2loopback
sudo udevadm trigger --subsystem-match=video4linux || true

# 5. Install systemd user service
echo "[*] Installing systemd user service..."
mkdir -p "$HOME/.config/systemd/user"
install -Dm644 "$REPO_DIR/systemd/user/surface-camera-bridge.service" \
    "$HOME/.config/systemd/user/surface-camera-bridge.service"
systemctl --user daemon-reload

read -r -p "Enable surface-camera-bridge.service to run automatically at login? (Leave 'n' if you prefer on-demand via zoom-surface) [y/N] " ENABLE_SVC
ENABLE_SVC="${ENABLE_SVC:-N}"
if [[ "$ENABLE_SVC" =~ ^[Yy]$ ]]; then
    systemctl --user enable --now surface-camera-bridge.service
    echo "[*] Service enabled and started."
else
    echo "[*] Service installed (manual/on-demand start: systemctl --user start surface-camera-bridge.service)."
fi

# 6. Optional Zoom wrapper
read -r -p "Install /usr/local/bin/zoom-surface wrapper (auto-starts camera bridge when Zoom opens)? [Y/n] " INSTALL_ZOOM
INSTALL_ZOOM="${INSTALL_ZOOM:-Y}"
if [[ "$INSTALL_ZOOM" =~ ^[Yy]$ ]]; then
    sudo install -Dm755 "$REPO_DIR/scripts/zoom-surface" /usr/local/bin/zoom-surface
    sudo ln -sf /usr/local/bin/zoom-surface /usr/local/bin/zoom
    echo "[*] Installed /usr/local/bin/zoom-surface and symlink /usr/local/bin/zoom."
fi

echo
echo "=== Installation Complete ==="
echo "Verify virtual camera device: ls -l /dev/video20"
echo "Test bridge manually: systemctl --user start surface-camera-bridge.service"
