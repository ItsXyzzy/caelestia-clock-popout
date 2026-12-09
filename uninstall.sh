#!/usr/bin/env bash
#
# Caelestia clock popout: uninstaller
#
# Reverses the five small patches (falling back to the backups the installer made),
# restores the stock bar clock, and removes the popout and its services.
# Your timers, countdowns and holiday cache in ~/.local/state/caelestia are kept.
#
# Usage: ./uninstall.sh
#
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
XDG_CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}"
TARGET="$XDG_CONFIG/quickshell/caelestia"
PATCHES="$SCRIPT_DIR/patches"
BAK=".clock-bak"

if [ "$EUID" -eq 0 ]; then
    echo "Don't run this with sudo. It works on your user config."
    exit 1
fi

if [ ! -d "$TARGET" ]; then
    echo "Nothing to uninstall: $TARGET doesn't exist."
    exit 0
fi

echo "Removing the clock popout..."

# Reverse-patch first, so changes other mods made to these files since are kept.
# Only if that fails, put the backup back.
for entry in "Bar.qml.patch|modules/bar/Bar.qml" "Content.qml.patch|modules/bar/popouts/Content.qml" "Wrapper.qml.patch|modules/bar/popouts/Wrapper.qml" "ContentWindow.qml.patch|modules/drawers/ContentWindow.qml" "Interactions.qml.patch|modules/drawers/Interactions.qml"; do
    IFS="|" read -r name file <<<"$entry"
    if command -v patch >/dev/null && patch -p1 -d "$TARGET" -R --dry-run -s <"$PATCHES/$name" >/dev/null 2>&1; then
        patch -p1 -d "$TARGET" -R -s --no-backup-if-mismatch <"$PATCHES/$name"
        rm -f "$TARGET/$file$BAK"
        echo "  ok:   $file"
    elif [ -f "$TARGET/$file$BAK" ]; then
        mv "$TARGET/$file$BAK" "$TARGET/$file"
        echo "  ok:   $file (restored from backup)"
    else
        echo "  skip: $file (not patched, or changed since; check it by hand)"
    fi
done

CLOCK="$TARGET/modules/bar/components/Clock.qml"
if [ -f "$CLOCK$BAK" ]; then
    mv "$CLOCK$BAK" "$CLOCK"
    echo "  ok:   modules/bar/components/Clock.qml (restored)"
else
    echo "  skip: modules/bar/components/Clock.qml (no backup found)"
fi

if [ -f "$TARGET/modules/bar/popouts/clock/ClockPopout.qml" ]; then
    rm -rf "$TARGET/modules/bar/popouts/clock"
    echo "  ok:   removed modules/bar/popouts/clock/"
fi

# Only remove services that are ours, checked by a line each one carries.
remove_service() {
    local file="$TARGET/services/$1.qml"
    if [ -f "$file" ] && grep -q "$2" "$file"; then
        rm -f "$file"
        echo "  ok:   removed services/$1.qml"
    fi
}
remove_service Chrono "Timer and stopwatch state for the clock popout"
remove_service Holidays "Public holidays for the calendar"
remove_service Countdowns "Countdowns to dates you pick on the calendar"
remove_service FocusStats "Focus (Pomodoro) history for the stats page"
remove_service WorldClocks "World clocks. Everything comes from the system"
if [ -f "$TARGET/services/ChronoLines.js" ] && grep -q "Flavour text for Focus" "$TARGET/services/ChronoLines.js"; then
    rm -f "$TARGET/services/ChronoLines.js"
    echo "  ok:   removed services/ChronoLines.js"
fi

ICONS_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/icons/hicolor/scalable/apps"
if ls "$ICONS_DIR"/caelestia-clock-*-symbolic.svg >/dev/null 2>&1; then
    rm -f "$ICONS_DIR"/caelestia-clock-*-symbolic.svg
    if command -v gtk-update-icon-cache >/dev/null && [ -f "$ICONS_DIR/../../icon-theme.cache" ]; then
        gtk-update-icon-cache -f -t -q "$ICONS_DIR/../.." || true
    fi
    echo "  ok:   removed notification icons"
fi

echo
echo "Done. Restart the shell."
echo "Your saved timers, countdowns and holiday cache are still in ~/.local/state/caelestia"
echo "(chrono.json, countdowns.json, holidays.json, focus-stats.json, world-clocks.json). Delete them too if you want a clean slate."
