# KWinDeck

[![CI](https://github.com/al4xdev/kwindeck/actions/workflows/ci.yml/badge.svg)](https://github.com/al4xdev/kwindeck/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)

Native console-style **Dashboard & Quick Panel** overlay for **KDE Plasma 6 (Wayland)**, built with Qt6/QML + LayerShellQt to run directly over fullscreen games (preserving VRR & Direct Scanout when hidden) and optionally act as a pure KWin console shell — no `gamescope` required.

## Demo

### Console Dashboard & Library Grid (`Super + Tab` / `Guide`)
![KWinDeck Dashboard](docs/media/dashboard.gif)

### Quick Panel — PipeWire Per-App Audio Mixer (`Super + G` / `Guide + A`)
![KWinDeck Quick Panel Audio](docs/media/quick-panel-audio.gif)

### Quick Panel — Media & Voice DJ, KDE Display (KScreen) & System Telemetry
![KWinDeck Quick Panel DJ Display System](docs/media/quick-panel-dj-display.gif)

### Quick Panel — Steam Achievements (`Super + G` / `Guide + A`)
![KWinDeck Steam Achievements](docs/media/quick-panel-achievements.gif)

## Features

- **Unified Console Dashboard (`Super + Tab` or controller `Guide` button):**
  - Automatically discovers installed Steam games (including multiple library folders and Flatpak Steam) with local artwork (`library_header.jpg` / `library_hero.jpg`), plus open KWin windows and external games.
  - Launch splash screen (`LaunchSplash`), single-focus switching, and close confirmation modal (`X`).
  - Sliding pages (`LB`/`RB`): **Home**, **Display (KScreen)**, and **System**, fully navigable with gamepad or keyboard.
- **Side Quick Panel (`Super + G` or `Guide + A`):**
  - **Audio & PipeWire Mixer:** switch output/microphone, mute, master/mic volume, and per-application volume sliders.
  - **Media (MPRIS2) + Optional Voice DJ:** playback controls + optional voice requests (`Y`) via Gemini + [`kiosktunes-mcp`](https://github.com/al4xdev/kiosktunes-mcp) (`uv`).
  - **KDE Display (`kscreen-doctor`):** output switcher, resolution/Hz, scale, Adaptive Sync (VRR), HDR, and WCG (with single-monitor blackout protection).
  - **System & Telemetry (NVIDIA & AMD/Intel DRM):** Gamer Mode toggle, GPU % / Temp °C / VRAM / CPU %, Steam achievements, power profile (`power-profiles-daemon`), and screenshot (`spectacle`).
- **Native KDE/Qt i18n:** automatically follows your KDE Plasma system language (English default + Brazilian Portuguese `pt_BR`).
- **Persistent Gamer Mode (`Super + Alt + G`):** stops `plasma-plasmashell.service` so only pure KWin runs, placing KWinDeck on `LayerBottom` behind fullscreen games.
- **Safe KDE Shortcut Backup & Restore:** `kwindeck-setup-shortcuts` backs up your original KWin shortcuts on first run and restores them with `--restore`.

## Shortcuts

| Action | Keyboard | Gamepad |
| :--- | :--- | :--- |
| **KWinDeck Dashboard / Launcher** | `Super + Tab` | `Guide` |
| **Quick Panel (Audio / Media / Display)** | `Super + G` | `Guide + A` |
| **Gamer Mode (Hide KDE Plasma)** | `Super + Alt + G` | System tab |
| **Navigate / Confirm / Close App / Back** | Arrows / `Enter` / `X` / `Esc` | `D-Pad` / `A` / `X` / `B` |
| **Voice DJ (optional)** | UI button | `Y` |

## Installation

### Arch Linux / CachyOS / EndeavourOS

> [!NOTE]
> AUR publishing (`yay -S kwindeck-git`) is temporarily pending while AUR new account registration is paused. In the meantime, you can install the pre-built Arch package from [GitHub Releases](https://github.com/al4xdev/kwindeck/releases/latest) or build directly with `makepkg`:

**Option 1 — Pre-built Arch package (`.pkg.tar.zst`):**

Download `kwindeck-git-*.pkg.tar.zst` from [Releases](https://github.com/al4xdev/kwindeck/releases/latest) and install with `pacman`:

```bash
sudo pacman -U kwindeck-git-*.pkg.tar.zst
```

**Option 2 — Build from the included `PKGBUILD`:**

```bash
git clone https://github.com/al4xdev/kwindeck.git
cd kwindeck/packaging/aur
makepkg -si
```

Register KDE Plasma 6 global shortcuts (automatically backs up your existing bindings) and start the user service:

```bash
kwindeck-setup-shortcuts
systemctl --user enable --now kwindeck.service
```

Optional — boot directly into Gamer Mode:

```bash
kwindeck-setup-shortcuts --enable-autostart
```

Before uninstalling via `pacman`/`yay`, restore your original KDE shortcuts:

```bash
kwindeck-setup-shortcuts --restore
```

### Manual Build (Any KDE Plasma 6 Wayland Distro)

Install the Qt6 / KDE Frameworks 6 build dependencies for your distro:

- **Fedora KDE:**
  ```bash
  sudo dnf install cmake ninja-build gcc-c++ pkgconf-pkg-config \
    qt6-qtbase-devel qt6-qtwayland-devel qt6-qtdeclarative-devel \
    qt6-qtsvg-devel qt6-qtmultimedia-devel qt6-qttools-devel qt6-linguist \
    layer-shell-qt-devel kf6-kwindowsystem-devel libevdev-devel \
    pulseaudio-utils kscreen spectacle kf6-kconfig kf6-kservice python3 python3-dbus
  ```
- **Debian 13 (Trixie) / Ubuntu 25.04+ / Kubuntu / KDE Neon:**
  ```bash
  sudo apt install cmake ninja-build g++ pkg-config \
    qt6-base-dev qt6-wayland-dev qt6-declarative-dev \
    qt6-svg-dev qt6-multimedia-dev qt6-tools-dev qt6-l10n-tools \
    liblayershellqtinterface-dev libkf6windowsystem-dev libevdev-dev \
    pulseaudio-utils kscreen kde-spectacle libkf6config-bin libkf6service-bin python3 python3-dbus
  ```
- **openSUSE Tumbleweed:**
  ```bash
  sudo zypper install cmake ninja gcc-c++ pkgconf-pkg-config \
    qt6-base-devel qt6-wayland-devel qt6-declarative-devel \
    qt6-svg-devel qt6-multimedia-devel qt6-tools-devel qt6-tools-linguist qt6-linguist-devel \
    layer-shell-qt6-devel kf6-kwindowsystem-devel libevdev-devel \
    pulseaudio-utils kscreen6 spectacle kf6-kconfig kf6-kservice python3 python3-dbus-python
  ```

Then build and install locally (`~/.local`) or system-wide (`/usr`):

```bash
cmake -B build -G Ninja -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX="$HOME/.local" \
  -DCMAKE_SKIP_INSTALL_RPATH=ON -DKWINDECK_DEV_SOURCE_FALLBACK=OFF
cmake --build build
cmake --install build
kwindeck-setup-shortcuts
systemctl --user enable --now kwindeck.service
```

### Uninstall (local install)

Restores your original KDE shortcuts and removes all installed files:

```bash
./scripts/uninstall.sh
```

## Configuration

User configuration lives in `~/.config/kwindeck/` (`0700` dir, `0600` config):

- `config.json` — optional API keys (SteamGridDB, Steam Web API, Gemini), `steamPath` (empty = auto), `geminiModel`, `sfxEnabled`, `autoOpenOnGamerMode`.
- `games.json` — external games/apps added from the Dashboard.
- `shortcuts-backup.json` — automatic backup of your original KWin shortcuts created by `kwindeck-setup-shortcuts`.

## License

[MIT](LICENSE)
