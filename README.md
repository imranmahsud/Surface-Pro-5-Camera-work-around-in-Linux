# Surface Pro 5 Camera Workaround in Linux

A complete, lightweight workaround to make the **Microsoft Surface Pro 5 (2017)** internal cameras work seamlessly in **V4L2-only Linux applications** (such as Zoom, Microsoft Teams, Discord, OBS Studio, Cheese, and Chromium/Firefox browsers that don't yet default to PipeWire camera portals).

---

## Why This Workaround Is Needed

The Microsoft Surface Pro 5 uses **Intel IPU3** (`ipu3-cio2` + `ipu3-imgu`) with MIPI CSI-2 sensors:
- **Front Camera:** `ov5693` (`\_SB_.PCI0.I2C2.CAMF`)
- **Rear Camera:** `ov8865` (`\_SB_.PCI0.I2C3.CAMR`)
- **VCM Autofocus Driver:** `dw9719`

Unlike standard USB UVC webcams, these raw IPU3 cameras cannot be read directly by standard V4L2 applications. They require **`libcamera`** and **PipeWire** (`libspa-0.2-libcamera`) to handle sensor initialization, debayering, and auto-exposure.

### How It Works

This workaround creates a virtual V4L2 webcam (`/dev/video20`, labeled **"Surface Camera"**) using `v4l2loopback` and bridges the PipeWire `libcamera` stream into it via a GStreamer `systemd --user` service:

```mermaid
flowchart LR
    A["ov5693 Front Camera<br/>(Intel IPU3 CIO2/ImgU)"] --> B["libcamera<br/>(IPA + Debayer)"]
    B --> C["PipeWire<br/>(libspa-0.2-libcamera)"]
    C --> D["GStreamer Bridge<br/>(pipewiresrc -> videoconvert -> v4l2sink)"]
    D --> E["/dev/video20<br/>(v4l2loopback: 'Surface Camera')"]
    E --> F["Zoom / Chrome / OBS / Discord"]
```

---

## Tested Environment

- **Device:** Microsoft Surface Pro 5 (1796)
- **OS:** Debian GNU/Linux 13 (trixie) `x86_64`
- **Kernel:** `7.3.4-2-surface` (from [linux-surface](https://github.com/linux-surface/linux-surface))
- **libcamera:** `0.4.0-7`
- **PipeWire:** `1.4.2-1`
- **GStreamer:** `1.26.2`
- **v4l2loopback:** `0.15.0-2`

---

## Prerequisites & Dependencies

### 1. `linux-surface` Kernel (Required)
Stock distribution kernels may lack complete IPU3 / Surface ACPI camera support or patches. Install the **linux-surface** kernel first by following the official guide:
👉 [linux-surface Installation & Setup](https://github.com/linux-surface/linux-surface/wiki/Installation-and-Setup)

Verify your cameras are detected by `libcamera` before applying this workaround:
```bash
cam -l
```
Expected output:
```text
Available cameras:
1: Internal back camera (\_SB_.PCI0.I2C3.CAMR)
2: Internal front camera (\_SB_.PCI0.I2C2.CAMF)
```

### 2. Required Packages

#### Debian / Ubuntu (APT)
All required packages are listed in [`dependencies/debian-ubuntu-packages.txt`](dependencies/debian-ubuntu-packages.txt):

```bash
sudo apt-get update
grep -vE '^\s*(#|$)' dependencies/debian-ubuntu-packages.txt | xargs sudo apt-get install -y
```

| Component | Packages | Purpose |
| :--- | :--- | :--- |
| **Virtual Camera** | `v4l2loopback-dkms`, `v4l2loopback-utils` | Creates `/dev/video20` virtual V4L2 device |
| **Camera Stack** | `libcamera-ipa`, `libcamera-tools`, `libcamera-v4l2` | Hardware ISP/IPA pipeline & `cam` CLI |
| **PipeWire** | `pipewire`, `wireplumber`, `libspa-0.2-libcamera` | Exposes `libcamera` sources to PipeWire |
| **GStreamer** | `gstreamer1.0-tools`, `gstreamer1.0-pipewire`, `gstreamer1.0-libcamera`, `gstreamer1.0-plugins-base`, `gstreamer1.0-plugins-good`, `gstreamer1.0-plugins-bad` | Bridges `pipewiresrc` to `v4l2sink` (`1280x720@30fps`) |

#### Arch Linux (Reference)
```bash
sudo pacman -S v4l2loopback-dkms libcamera libcamera-ipa pipewire pipewire-libcamera wireplumber gstreamer gst-plugin-pipewire gst-plugins-base gst-plugins-good gst-plugins-bad
```

#### Fedora (Reference)
```bash
sudo dnf install v4l2loopback libcamera libcamera-ipa pipewire pipewire-plugin-libcamera wireplumber gstreamer1 gstreamer1-plugin-pipewire gstreamer1-plugins-base gstreamer1-plugins-good gstreamer1-plugins-bad-free
```

---

## Quick Installation

```bash
git clone https://github.com/imranmahsud/Surface-Pro-5-Camera-work-around-in-Linux.git
cd Surface-Pro-5-Camera-work-around-in-Linux
chmod +x install.sh uninstall.sh scripts/zoom-surface
./install.sh
```

The installer will:
1. Check for the `linux-surface` kernel.
2. Optionally install all APT dependencies from `dependencies/debian-ubuntu-packages.txt`.
3. Install kernel module configs (`/etc/modprobe.d/v4l2loopback.conf`, `/etc/modules-load.d/v4l2loopback.conf`, `/etc/modules-load.d/dw9719.conf`).
4. Install udev permissions (`/etc/udev/rules.d/99-v4l2loopback.rules`) so `/dev/video20` is accessible without root.
5. Install the user systemd service (`~/.config/systemd/user/surface-camera-bridge.service`).
6. Optionally install `/usr/local/bin/zoom-surface` (and symlink `/usr/local/bin/zoom`) to start/stop the camera bridge automatically when Zoom runs.

---

## Repository Structure

```text
.
├── config/
│   ├── modprobe.d/
│   │   └── v4l2loopback.conf          # Creates /dev/video20 ("Surface Camera") with exclusive_caps=1
│   ├── modules-load.d/
│   │   ├── dw9719.conf                # Loads dw9719 VCM autofocus module at boot
│   │   └── v4l2loopback.conf          # Loads v4l2loopback module at boot
│   └── udev/
│       └── 99-v4l2loopback.rules      # Grants video group & user access (MODE=0666, TAG+=uaccess)
├── dependencies/
│   └── debian-ubuntu-packages.txt     # Complete APT dependency manifest
├── scripts/
│   └── zoom-surface                   # Zoom launcher wrapper (auto-starts/stops bridge)
├── systemd/
│   └── user/
│       └── surface-camera-bridge.service  # GStreamer PipeWire -> /dev/video20 service
├── install.sh                         # Automated installer
├── uninstall.sh                       # Clean uninstaller
├── LICENSE                            # MIT License
└── README.md
```

---

## Usage

### Option A: Automatic On-Demand for Zoom (Recommended)
Running `zoom` (via `/usr/local/bin/zoom -> /usr/local/bin/zoom-surface`) automatically:
1. Ensures `v4l2loopback` is loaded (`/dev/video20`).
2. Starts `surface-camera-bridge.service`.
3. Launches `/opt/zoom/ZoomLauncher`.
4. Stops `surface-camera-bridge.service` when Zoom exits to save CPU and battery.

> **Tip:** If your desktop launcher (`.desktop` file) hardcodes `/usr/bin/zoom`, copy `/usr/share/applications/Zoom.desktop` to `~/.local/share/applications/Zoom.desktop` and change `Exec=/usr/bin/zoom %U` to `Exec=/usr/local/bin/zoom-surface %U`.

In Zoom, go to **Settings → Video** and select **Surface Camera**.

### Option B: Always-On or Manual Control (Any App)
For Firefox, Chrome, OBS Studio, Discord, or Teams:

```bash
# Start manually when needed
systemctl --user start surface-camera-bridge.service

# Stop when done
systemctl --user stop surface-camera-bridge.service

# Or enable permanently on login
systemctl --user enable --now surface-camera-bridge.service
```

### Switching to the Rear Camera
By default, `surface-camera-bridge.service` uses the front camera (`libcamera_input.__SB_.PCI0.I2C2.CAMF`).
To use the rear camera instead, edit `~/.config/systemd/user/surface-camera-bridge.service` and replace:
- `libcamera_input.__SB_.PCI0.I2C2.CAMF` → `libcamera_input.__SB_.PCI0.I2C3.CAMR`

Then reload and restart:
```bash
systemctl --user daemon-reload
systemctl --user restart surface-camera-bridge.service
```

---

## Troubleshooting

1. **Verify `/dev/video20` exists:**
   ```bash
   v4l2-ctl --list-devices
   ```
   You should see `Surface Camera (platform:v4l2loopback-020): /dev/video20`.

2. **Verify PipeWire sees the `libcamera` nodes:**
   ```bash
   pw-cli ls Node | grep -E "node.name|node.description"
   ```
   Look for `libcamera_input.__SB_.PCI0.I2C2.CAMF` (`Built-in Front Camera`).

3. **Check service logs:**
   ```bash
   journalctl --user -u surface-camera-bridge.service -n 50 --no-pager
   ```

4. **Test the GStreamer pipeline directly:**
   ```bash
   gst-launch-1.0 pipewiresrc target-object="libcamera_input.__SB_.PCI0.I2C2.CAMF" ! video/x-raw,width=1280,height=720,framerate=30/1 ! videoconvert ! v4l2sink device=/dev/video20
   ```

5. **Secure Boot & `v4l2loopback-dkms`:**
   If Secure Boot is enabled and `modprobe v4l2loopback` fails with `Key was rejected by service`, either enroll your MOK key for DKMS or disable Secure Boot in UEFI.

---

## Uninstall

```bash
./uninstall.sh
```

---

## License

This project is licensed under the MIT License — see the [LICENSE](LICENSE) file for details.
