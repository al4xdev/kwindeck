#!/usr/bin/env bash
set -euo pipefail

PREFIX="${PREFIX:-$HOME/.local}"
CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
BACKUP_DIR="$(mktemp -d "${TMPDIR:-/tmp}/kwindeck-uninstall-XXXXXX")"

systemctl --user disable --now kwindeck.service 2>/dev/null || true

if [[ "$(systemctl --user show -p LoadState --value plasma-plasmashell.service 2>/dev/null || true)" == "loaded" ]]; then
  if ! systemctl --user is-active --quiet plasma-plasmashell.service; then
    systemctl --user start plasma-plasmashell.service || true
  fi
fi

SETUP_BIN="$(command -v kwindeck-setup-shortcuts || echo "$PREFIX/bin/kwindeck-setup-shortcuts")"
if [[ -x "$SETUP_BIN" ]]; then
  "$SETUP_BIN" --restore || true
fi

for f in \
  "$CONFIG_HOME/systemd/user/kwindeck.service" \
  "$CONFIG_HOME/autostart/kwindeck-gamemode.desktop" \
  "$PREFIX/bin/kwindeck" \
  "$PREFIX/bin/kwindeck-toggle-gamemode" \
  "$PREFIX/bin/kwindeck-gamemode-startup" \
  "$PREFIX/bin/kwindeck-setup-shortcuts" \
  "$PREFIX/lib/systemd/user/kwindeck.service" \
  "$PREFIX/share/applications/kwindeck-dashboard.desktop" \
  "$PREFIX/share/applications/kwindeck-quick.desktop" \
  "$PREFIX/share/applications/kwindeck-toggle-gamemode.desktop" \
  "$PREFIX/share/kwindeck"; do
  if [[ -e "$f" || -L "$f" ]]; then
    mv --backup=numbered "$f" "$BACKUP_DIR/"
  fi
done

systemctl --user daemon-reload 2>/dev/null || true
echo "KWinDeck uninstalled (files moved to $BACKUP_DIR)."
