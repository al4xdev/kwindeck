#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PREFIX="${PREFIX:-$HOME/.local}"
CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"

if command -v pacman >/dev/null 2>&1; then
  echo "==> [1/4] Checking system dependencies (Arch Linux / KDE Plasma 6)..."
  REQUIRED_PKGS=(
    cmake ninja gcc pkgconf
    qt6-base qt6-wayland qt6-declarative qt6-svg qt6-multimedia qt6-tools
    layer-shell-qt kwindowsystem libevdev
    libpulse pipewire-pulse libkscreen spectacle python python-dbus
  )

  MISSING=()
  for pkg in "${REQUIRED_PKGS[@]}"; do
    if ! pacman -Q "$pkg" &>/dev/null; then
      MISSING+=("$pkg")
    fi
  done

  if (( ${#MISSING[@]} > 0 )); then
    echo "Installing missing packages via pacman: ${MISSING[*]}"
    sudo pacman -S --needed "${MISSING[@]}"
  fi
else
  echo "==> [1/4] pacman not found; assuming Qt6/KF6 dependencies are already installed."
fi

echo "==> [2/4] Building KWinDeck (Qt6/QML + LayerShellQt)..."
cmake -S "$REPO_DIR" -B "$REPO_DIR/build" -G Ninja \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX="$PREFIX" \
  -DCMAKE_SKIP_INSTALL_RPATH=ON \
  -DKWINDECK_DEV_SOURCE_FALLBACK=OFF
cmake --build "$REPO_DIR/build"

echo "==> [3/4] Installing into $PREFIX..."
cmake --install "$REPO_DIR/build"

if [[ "$PREFIX" != "/usr" ]]; then
  mkdir -p "$CONFIG_HOME/systemd/user"
  ln -sf "$PREFIX/lib/systemd/user/kwindeck.service" "$CONFIG_HOME/systemd/user/kwindeck.service"
fi

systemctl --user daemon-reload

echo "==> [4/4] Registering KDE Plasma 6 global shortcuts..."
"$PREFIX/bin/kwindeck-setup-shortcuts"

echo ""
echo "KWinDeck installed successfully in $PREFIX!"
echo "  Super + Tab     -> Open/focus KWinDeck Dashboard"
echo "  Super + G       -> Toggle Quick Panel"
echo "  Super + Alt + G -> Toggle Gamer Mode"
echo "  Gamepad         -> Guide (Dashboard) | Guide + A (Quick Panel)"
echo ""
echo "Enable and start now: systemctl --user enable --now kwindeck.service"
echo "Optional Gamer Mode autostart: kwindeck-setup-shortcuts --enable-autostart"
