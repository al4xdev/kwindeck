#!/usr/bin/env bash
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PREFIX="${PREFIX:-$HOME/.local}"
CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"

assert_eq() {
  local label="$1" expected="$2" actual="$3"
  if [[ "$expected" != "$actual" ]]; then
    echo "FAIL [$label]: expected '$expected', got '$actual'" >&2
    exit 1
  fi
  echo "  OK [$label]: $actual"
}

assert_exists() {
  local path="$1"
  if [[ ! -e "$path" ]]; then
    echo "FAIL: expected path to exist: $path" >&2
    exit 1
  fi
}

assert_absent() {
  local path="$1"
  if [[ -e "$path" || -L "$path" ]]; then
    echo "FAIL: expected path to be absent: $path" >&2
    exit 1
  fi
}

echo "==> [1/4] Preparing baseline KDE shortcut config in $CONFIG_HOME"
mkdir -p "$CONFIG_HOME"

ORIG_WALK='Alt+Tab\tMeta+Tab,Alt+Tab\tMeta+Tab,Walk Through Windows'
ORIG_GRID='Meta+G,Meta+G,Toggle Grid View'
ORIG_OVERVIEW='Meta+W,Meta+W,Toggle Overview'

kwriteconfig6 --file kglobalshortcutsrc --group kwin --key 'Walk Through Windows' "$ORIG_WALK"
kwriteconfig6 --file kglobalshortcutsrc --group kwin --key 'Grid View' "$ORIG_GRID"
kwriteconfig6 --file kglobalshortcutsrc --group kwin --key 'Overview' "$ORIG_OVERVIEW"

echo "==> [2/4] Building and installing with CMake into $PREFIX"
cmake -S "$REPO_DIR" -B "$REPO_DIR/build" -G Ninja \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX="$PREFIX" \
  -DCMAKE_SKIP_INSTALL_RPATH=ON \
  -DKWINDECK_DEV_SOURCE_FALLBACK=OFF
cmake --build "$REPO_DIR/build"
cmake --install "$REPO_DIR/build"

mkdir -p "$CONFIG_HOME/systemd/user"
ln -sf "$PREFIX/lib/systemd/user/kwindeck.service" "$CONFIG_HOME/systemd/user/kwindeck.service"

for f in \
  "$PREFIX/bin/kwindeck" \
  "$PREFIX/bin/kwindeck-toggle-gamemode" \
  "$PREFIX/bin/kwindeck-gamemode-startup" \
  "$PREFIX/bin/kwindeck-setup-shortcuts" \
  "$PREFIX/lib/systemd/user/kwindeck.service" \
  "$CONFIG_HOME/systemd/user/kwindeck.service" \
  "$PREFIX/share/applications/kwindeck-dashboard.desktop" \
  "$PREFIX/share/applications/kwindeck-quick.desktop" \
  "$PREFIX/share/applications/kwindeck-toggle-gamemode.desktop" \
  "$PREFIX/share/kwindeck/autostart/kwindeck-gamemode.desktop" \
  "$PREFIX/share/kwindeck/sfx/nav.wav" \
  "$PREFIX/share/kwindeck/voice-dj/dj_agent.py" \
  "$PREFIX/share/licenses/kwindeck/LICENSE"; do
  assert_exists "$f"
done

set +e
HEADLESS_OUT="$(QT_FORCE_STDERR_LOGGING=1 "$PREFIX/bin/kwindeck" 2>&1)"
HEADLESS_RC=$?
set -e
assert_eq "headless kwindeck exits 1 without WAYLAND_DISPLAY" "1" "$HEADLESS_RC"
if [[ "$HEADLESS_OUT" != *"WAYLAND_DISPLAY"* ]]; then
  echo "FAIL: expected WAYLAND_DISPLAY message, got: $HEADLESS_OUT" >&2
  exit 1
fi
echo "  OK [headless guard]: $HEADLESS_OUT"

echo "==> [3/4] Running kwindeck-setup-shortcuts and verifying backup, idempotency, and autostart"
"$PREFIX/bin/kwindeck-setup-shortcuts" --enable-autostart

BACKUP_FILE="$CONFIG_HOME/kwindeck/shortcuts-backup.json"
assert_exists "$BACKUP_FILE"
assert_eq "backup file permissions" "600" "$(stat -c '%a' "$BACKUP_FILE")"
assert_exists "$CONFIG_HOME/autostart/kwindeck-gamemode.desktop"
assert_eq "dashboard shortcut set" "Meta+Tab" "$(kreadconfig6 --file kglobalshortcutsrc --group services --group kwindeck-dashboard.desktop --key _launch)"
assert_eq "quick shortcut set" "Meta+G" "$(kreadconfig6 --file kglobalshortcutsrc --group services --group kwindeck-quick.desktop --key _launch)"
assert_eq "gamemode shortcut set" "Meta+Alt+G" "$(kreadconfig6 --file kglobalshortcutsrc --group services --group kwindeck-toggle-gamemode.desktop --key _launch)"
assert_eq "unrelated Overview shortcut untouched" "$ORIG_OVERVIEW" "$(kreadconfig6 --file kglobalshortcutsrc --group kwin --key 'Overview')"

BACKUP_SHA_1="$(sha256sum "$BACKUP_FILE" | awk '{print $1}')"
"$PREFIX/bin/kwindeck-setup-shortcuts"
BACKUP_SHA_2="$(sha256sum "$BACKUP_FILE" | awk '{print $1}')"
assert_eq "second run preserves original backup" "$BACKUP_SHA_1" "$BACKUP_SHA_2"

echo "==> [4/4] Running scripts/uninstall.sh and verifying full reversal"
PREFIX="$PREFIX" bash "$REPO_DIR/scripts/uninstall.sh"

assert_absent "$BACKUP_FILE"
assert_absent "$CONFIG_HOME/autostart/kwindeck-gamemode.desktop"
assert_eq "Walk Through Windows restored" "$ORIG_WALK" "$(kreadconfig6 --file kglobalshortcutsrc --group kwin --key 'Walk Through Windows')"
assert_eq "Grid View restored" "$ORIG_GRID" "$(kreadconfig6 --file kglobalshortcutsrc --group kwin --key 'Grid View')"
assert_eq "unrelated Overview still untouched" "$ORIG_OVERVIEW" "$(kreadconfig6 --file kglobalshortcutsrc --group kwin --key 'Overview')"
assert_eq "dashboard shortcut removed" "" "$(kreadconfig6 --file kglobalshortcutsrc --group services --group kwindeck-dashboard.desktop --key _launch)"
assert_eq "quick shortcut removed" "" "$(kreadconfig6 --file kglobalshortcutsrc --group services --group kwindeck-quick.desktop --key _launch)"
assert_eq "gamemode shortcut removed" "" "$(kreadconfig6 --file kglobalshortcutsrc --group services --group kwindeck-toggle-gamemode.desktop --key _launch)"

for f in \
  "$PREFIX/bin/kwindeck" \
  "$PREFIX/bin/kwindeck-toggle-gamemode" \
  "$PREFIX/bin/kwindeck-gamemode-startup" \
  "$PREFIX/bin/kwindeck-setup-shortcuts" \
  "$PREFIX/lib/systemd/user/kwindeck.service" \
  "$CONFIG_HOME/systemd/user/kwindeck.service" \
  "$PREFIX/share/applications/kwindeck-dashboard.desktop" \
  "$PREFIX/share/applications/kwindeck-quick.desktop" \
  "$PREFIX/share/applications/kwindeck-toggle-gamemode.desktop" \
  "$PREFIX/share/kwindeck"; do
  assert_absent "$f"
done

echo "ALL_LOCAL_LIFECYCLE_TESTS_PASSED"
