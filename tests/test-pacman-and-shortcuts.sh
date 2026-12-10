#!/usr/bin/env bash
set -euo pipefail

PKG_FILE="${1:?Usage: $0 <path-to-kwindeck-git.pkg.tar.zst>}"
TEST_USER="${TEST_USER:-builder}"
TEST_HOME="$(getent passwd "$TEST_USER" | cut -d: -f6)"
CFG_DIR="$TEST_HOME/.config"
KGLOBAL_RC="$CFG_DIR/kglobalshortcutsrc"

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

run_as_user() {
  su - "$TEST_USER" -c "$1"
}

echo "==> [1/5] Preparing baseline KDE shortcut config for user '$TEST_USER'"
mkdir -p "$CFG_DIR"
chown -R "$TEST_USER:$TEST_USER" "$CFG_DIR"

ORIG_WALK='Alt+Tab\tMeta+Tab,Alt+Tab\tMeta+Tab,Walk Through Windows'
ORIG_GRID='Meta+G,Meta+G,Toggle Grid View'
ORIG_OVERVIEW='Meta+W,Meta+W,Toggle Overview'

run_as_user "kwriteconfig6 --file kglobalshortcutsrc --group kwin --key 'Walk Through Windows' '$ORIG_WALK'"
run_as_user "kwriteconfig6 --file kglobalshortcutsrc --group kwin --key 'Grid View' '$ORIG_GRID'"
run_as_user "kwriteconfig6 --file kglobalshortcutsrc --group kwin --key 'Overview' '$ORIG_OVERVIEW'"
BEFORE_SHA="$(sha256sum "$KGLOBAL_RC" | awk '{print $1}')"

echo "==> [2/5] Installing package via pacman -U: $PKG_FILE"
pacman -U --noconfirm "$PKG_FILE"

for f in \
  /usr/bin/kwindeck \
  /usr/bin/kwindeck-toggle-gamemode \
  /usr/bin/kwindeck-gamemode-startup \
  /usr/bin/kwindeck-setup-shortcuts \
  /usr/lib/systemd/user/kwindeck.service \
  /usr/share/applications/kwindeck-dashboard.desktop \
  /usr/share/applications/kwindeck-quick.desktop \
  /usr/share/applications/kwindeck-toggle-gamemode.desktop \
  /usr/share/kwindeck/autostart/kwindeck-gamemode.desktop \
  /usr/share/kwindeck/sfx/nav.wav \
  /usr/share/kwindeck/voice-dj/dj_agent.py \
  /usr/share/licenses/kwindeck-git/LICENSE; do
  assert_exists "$f"
done

assert_absent /etc/xdg/autostart/kwindeck-gamemode.desktop

AFTER_INSTALL_SHA="$(sha256sum "$KGLOBAL_RC" | awk '{print $1}')"
assert_eq "pacman -U does not touch user kglobalshortcutsrc" "$BEFORE_SHA" "$AFTER_INSTALL_SHA"

set +e
HEADLESS_OUT="$(QT_FORCE_STDERR_LOGGING=1 /usr/bin/kwindeck 2>&1)"
HEADLESS_RC=$?
set -e
assert_eq "headless kwindeck exits 1 without WAYLAND_DISPLAY" "1" "$HEADLESS_RC"
if [[ "$HEADLESS_OUT" != *"WAYLAND_DISPLAY"* ]]; then
  echo "FAIL: expected WAYLAND_DISPLAY message, got: $HEADLESS_OUT" >&2
  exit 1
fi
echo "  OK [headless guard]: $HEADLESS_OUT"

echo "==> [3/5] Running kwindeck-setup-shortcuts --enable-autostart (and testing idempotency)"
run_as_user "kwindeck-setup-shortcuts --enable-autostart"

BACKUP_FILE="$CFG_DIR/kwindeck/shortcuts-backup.json"
assert_exists "$BACKUP_FILE"
assert_eq "backup file permissions" "600" "$(stat -c '%a' "$BACKUP_FILE")"
assert_exists "$CFG_DIR/autostart/kwindeck-gamemode.desktop"

BACKUP_SHA_1="$(sha256sum "$BACKUP_FILE" | awk '{print $1}')"
assert_eq "dashboard shortcut set" "Meta+Tab" "$(run_as_user "kreadconfig6 --file kglobalshortcutsrc --group services --group kwindeck-dashboard.desktop --key _launch")"
assert_eq "quick shortcut set" "Meta+G" "$(run_as_user "kreadconfig6 --file kglobalshortcutsrc --group services --group kwindeck-quick.desktop --key _launch")"
assert_eq "gamemode shortcut set" "Meta+Alt+G" "$(run_as_user "kreadconfig6 --file kglobalshortcutsrc --group services --group kwindeck-toggle-gamemode.desktop --key _launch")"
assert_eq "unrelated Overview shortcut untouched" "$ORIG_OVERVIEW" "$(run_as_user "kreadconfig6 --file kglobalshortcutsrc --group kwin --key 'Overview'")"

run_as_user "kwindeck-setup-shortcuts"
BACKUP_SHA_2="$(sha256sum "$BACKUP_FILE" | awk '{print $1}')"
assert_eq "second run preserves original backup" "$BACKUP_SHA_1" "$BACKUP_SHA_2"

echo "==> [4/5] Running kwindeck-setup-shortcuts --restore"
run_as_user "kwindeck-setup-shortcuts --restore"

assert_absent "$BACKUP_FILE"
assert_absent "$CFG_DIR/autostart/kwindeck-gamemode.desktop"
assert_eq "Walk Through Windows restored" "$ORIG_WALK" "$(run_as_user "kreadconfig6 --file kglobalshortcutsrc --group kwin --key 'Walk Through Windows'")"
assert_eq "Grid View restored" "$ORIG_GRID" "$(run_as_user "kreadconfig6 --file kglobalshortcutsrc --group kwin --key 'Grid View'")"
assert_eq "unrelated Overview still untouched" "$ORIG_OVERVIEW" "$(run_as_user "kreadconfig6 --file kglobalshortcutsrc --group kwin --key 'Overview'")"
assert_eq "dashboard shortcut removed" "" "$(run_as_user "kreadconfig6 --file kglobalshortcutsrc --group services --group kwindeck-dashboard.desktop --key _launch")"
assert_eq "quick shortcut removed" "" "$(run_as_user "kreadconfig6 --file kglobalshortcutsrc --group services --group kwindeck-quick.desktop --key _launch")"
assert_eq "gamemode shortcut removed" "" "$(run_as_user "kreadconfig6 --file kglobalshortcutsrc --group services --group kwindeck-toggle-gamemode.desktop --key _launch")"

echo "==> [5/5] Uninstalling via pacman -Rns and verifying zero leftover system files"
pacman -Rns --noconfirm kwindeck-git

if pacman -Q kwindeck-git &>/dev/null; then
  echo "FAIL: kwindeck-git still registered in pacman" >&2
  exit 1
fi

for f in \
  /usr/bin/kwindeck \
  /usr/bin/kwindeck-toggle-gamemode \
  /usr/bin/kwindeck-gamemode-startup \
  /usr/bin/kwindeck-setup-shortcuts \
  /usr/lib/systemd/user/kwindeck.service \
  /usr/share/applications/kwindeck-dashboard.desktop \
  /usr/share/applications/kwindeck-quick.desktop \
  /usr/share/applications/kwindeck-toggle-gamemode.desktop \
  /usr/share/kwindeck \
  /usr/share/licenses/kwindeck-git \
  /etc/xdg/autostart/kwindeck-gamemode.desktop; do
  assert_absent "$f"
done

echo "ALL_LIFECYCLE_TESTS_PASSED"
