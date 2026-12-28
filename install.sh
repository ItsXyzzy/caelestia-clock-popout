#!/usr/bin/env bash
#
# Caelestia clock popout: installer
#
# Adds a calendar / timer / stopwatch / world clock popout to the bar clock, turns the clock into
# a countdown while a timer runs, and adds Pomodoro, holidays and countdowns.
# Installs into your user config (~/.config/quickshell/caelestia). No sudo needed,
# and package updates won't overwrite it.
#
# Usage: ./install.sh [--country XX] [--refresh-days N] [--mute]
#
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SYSTEM_DIR="${CAELESTIA_SYSTEM_DIR:-/etc/xdg/quickshell/caelestia}"
XDG_CONFIG="${XDG_CONFIG_HOME:-$HOME/.config}"
TARGET="$XDG_CONFIG/quickshell/caelestia"
SRC="$SCRIPT_DIR/qml"
PATCHES="$SCRIPT_DIR/patches"
BAK=".clock-bak"

COUNTRY=""
COUNTRY_SET=0
REFRESH_DAYS=30
MUTE=0
ICONS_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/icons/hicolor/scalable/apps"

usage() {
    cat <<'EOF2'
Usage: ./install.sh [--country XX] [--refresh-days N] [--mute]

  --country       Two-letter country code for public holidays, like IE or GB.
                  Leave it out to detect it from your timezone (recommended),
                  or use --country none to turn holidays off.
  --refresh-days  How many days a cached year of holidays is kept before it's
                  fetched again (1-365, default 30). Only last year to next year
                  are saved either way.
  --mute          No sound when a timer or focus phase ends (notifications only).

Without options it asks, when run in a terminal. Run it again any time to change it.
EOF2
}

while [ $# -gt 0 ]; do
    case "$1" in
        --country)   [ $# -ge 2 ] || { echo "--country needs a value."; exit 1; }
                     COUNTRY="$2"; COUNTRY_SET=1; shift 2 ;;
        --country=*) COUNTRY="${1#*=}"; COUNTRY_SET=1; shift ;;
        --refresh-days)   [ $# -ge 2 ] || { echo "--refresh-days needs a value."; exit 1; }
                          REFRESH_DAYS="$2"; shift 2 ;;
        --refresh-days=*) REFRESH_DAYS="${1#*=}"; shift ;;
        --mute)           MUTE=1; shift ;;
        -h|--help)   usage; exit 0 ;;
        *)           echo "Unknown option: $1"; usage; exit 1 ;;
    esac
done

COUNTRY="$(printf '%s' "$COUNTRY" | tr '[:lower:]' '[:upper:]')"
case "$COUNTRY" in ""|NONE|[A-Z][A-Z]) ;; *) echo "--country must be a two-letter code like IE, or 'none'."; exit 1 ;; esac
if ! [[ "$REFRESH_DAYS" =~ ^[0-9]+$ ]] || [ "$REFRESH_DAYS" -lt 1 ] || [ "$REFRESH_DAYS" -gt 365 ]; then
    echo "--refresh-days must be a whole number from 1 to 365."
    exit 1
fi

if [ "$EUID" -eq 0 ]; then
    echo "Don't run this with sudo. It installs into your user config."
    exit 1
fi

command -v patch >/dev/null || { echo "This needs the 'patch' command. Install it (e.g. 'sudo pacman -S patch') and try again."; exit 1; }

# Check everything before writing anything.
if [ -d "$TARGET" ]; then ROOT="$TARGET"; else ROOT="$SYSTEM_DIR"; fi

if [ ! -f "$ROOT/modules/bar/components/Clock.qml" ]; then
    echo "Couldn't find Caelestia's bar clock under $ROOT."
    echo "Install caelestia-shell first, or set CAELESTIA_SYSTEM_DIR."
    exit 1
fi

missing=()
[ -f "$ROOT/components/controls/CircularProgress.qml" ] && grep -q "wavy" "$ROOT/components/controls/CircularProgress.qml" || missing+=("the wavy CircularProgress control")
[ -f "$ROOT/components/controls/IconTextButton.qml" ] || missing+=("components/controls/IconTextButton.qml")
[ -f "$ROOT/components/controls/StyledSwitch.qml" ] || missing+=("components/controls/StyledSwitch.qml")
grep -rqs "import M3Shapes" "$ROOT/modules" || missing+=("the M3Shapes module")
grep -rqs "Caelestia.I18n" "$ROOT/modules" "$ROOT/services" || missing+=("the Caelestia.I18n module")
grep -qs "Requests.get" "$ROOT/services/Weather.qml" || missing+=("Caelestia's Requests helper")
grep -rqs "import Caelestia.Scheme" "$ROOT/modules/bar" || missing+=("the Caelestia.Scheme module (caelestia-shell 2.7.0 or newer)")
if [ "${#missing[@]}" -gt 0 ]; then
    echo "This mod needs a newer Caelestia. Missing:"
    printf '  - %s\n' "${missing[@]}"
    echo "Nothing was changed."
    exit 1
fi

# name | file | marker that means it's already applied
PATCH_LIST=(
    "Bar.qml.patch|modules/bar/Bar.qml|id === \"clock\""
    "Content.qml.patch|modules/bar/popouts/Content.qml|ClockPopout"
    "Wrapper.qml.patch|modules/bar/popouts/Wrapper.qml|Countdowns.composing"
    "ContentWindow.qml.patch|modules/drawers/ContentWindow.qml|Chrono.popoutPinned"
    "Interactions.qml.patch|modules/drawers/Interactions.qml|Chrono.popoutPinned"
)

conflicts=()
for entry in "${PATCH_LIST[@]}"; do
    IFS="|" read -r name file marker <<<"$entry"
    if grep -qs "$marker" "$ROOT/$file"; then
        continue
    fi
    if ! patch -p1 -d "$ROOT" --forward --dry-run -s <"$PATCHES/$name" >/dev/null 2>&1; then
        conflicts+=("$file")
    fi
done
if [ "${#conflicts[@]}" -gt 0 ]; then
    echo "These files are different from what the mod expects, so the patch won't apply:"
    printf '  - %s\n' "${conflicts[@]}"
    echo "Usually that means another mod changed them, or your Caelestia is a different version."
    echo "See 'Manual install' in the README. Nothing was changed."
    exit 1
fi

# Holidays country. Detection does the same thing the shell does at runtime.
detect_country() {
    local tz
    tz="$(timedatectl show -p Timezone --value 2>/dev/null || true)"
    [ -n "$tz" ] || tz="$(readlink -f /etc/localtime 2>/dev/null | sed 's|.*/zoneinfo/||')"
    for f in /usr/share/zoneinfo/zone.tab /usr/share/zoneinfo/zone1970.tab; do
        [ -f "$f" ] || continue
        awk -F'\t' -v tz="$tz" '$3==tz { split($1, c, ","); print c[1]; exit }' "$f"
        return
    done
}

if [ "$COUNTRY_SET" -eq 0 ] && [ -t 0 ]; then
    detected="$(detect_country || true)"
    echo
    if [ -n "$detected" ]; then
        echo "Public holidays: your timezone says you're in $detected."
    else
        echo "Public holidays: couldn't work out your country from the timezone."
    fi
    echo "  Enter    keep automatic detection (follows your timezone)"
    echo "  XX       use a two-letter country code instead"
    echo "  none     turn holidays off"
    read -rp "Choice: " reply || reply=""
    reply="$(printf '%s' "$reply" | tr '[:lower:]' '[:upper:]')"
    case "$reply" in ""|AUTO) COUNTRY="" ;; NONE|[A-Z][A-Z]) COUNTRY="$reply" ;; *) echo "Not a country code, keeping automatic."; COUNTRY="" ;; esac
fi

echo
echo "Installing the clock popout..."

# A user copy takes priority over /etc/xdg and survives package updates.
if [ ! -d "$TARGET" ]; then
    echo "-> Copying $SYSTEM_DIR to $TARGET"
    mkdir -p "$XDG_CONFIG/quickshell"
    cp -r "$SYSTEM_DIR" "$TARGET"
fi

# Only the first backup is kept, so running the installer twice never overwrites the original.
backup() {
    [ -f "$TARGET/$1$BAK" ] || cp "$TARGET/$1" "$TARGET/$1$BAK"
}

for entry in "${PATCH_LIST[@]}"; do
    IFS="|" read -r name file marker <<<"$entry"
    if grep -qs "$marker" "$TARGET/$file"; then
        echo "  ok:   $file (already patched)"
        continue
    fi
    backup "$file"
    patch -p1 -d "$TARGET" --forward -s --no-backup-if-mismatch <"$PATCHES/$name"
    echo "  ok:   $file"
done

backup "modules/bar/components/Clock.qml"
cp "$SRC/modules/bar/components/Clock.qml" "$TARGET/modules/bar/components/Clock.qml"
echo "  ok:   modules/bar/components/Clock.qml"

mkdir -p "$TARGET/modules/bar/popouts/clock"
cp "$SRC"/modules/bar/popouts/clock/*.qml "$TARGET/modules/bar/popouts/clock/"
echo "  ok:   modules/bar/popouts/clock/"

for s in Chrono Holidays Countdowns FocusStats WorldClocks; do
    cp "$SRC/services/$s.qml" "$TARGET/services/$s.qml"
done
cp "$SRC/services/ChronoLines.js" "$TARGET/services/ChronoLines.js"
echo "  ok:   services/Chrono.qml, Holidays.qml, Countdowns.qml, FocusStats.qml, WorldClocks.qml, ChronoLines.js"

if [ "$MUTE" -eq 1 ]; then soundOn=false; else soundOn=true; fi
sed -i "s/readonly property bool soundEnabled: [a-z]*/readonly property bool soundEnabled: $soundOn/" "$TARGET/services/Chrono.qml"
echo "  ok:   finish sound $([ "$MUTE" -eq 1 ] && echo off || echo on)"

# Notification icons. Named *-symbolic so Caelestia tints them with your scheme.
mkdir -p "$ICONS_DIR"
cp "$SCRIPT_DIR"/assets/icons/caelestia-clock-*-symbolic.svg "$ICONS_DIR/"
if command -v gtk-update-icon-cache >/dev/null && [ -f "$ICONS_DIR/../../icon-theme.cache" ]; then
    gtk-update-icon-cache -f -t -q "$ICONS_DIR/../.." || true
fi
echo "  ok:   notification icons"

sed -i "s/readonly property string countryOverride: \"[A-Z]*\"/readonly property string countryOverride: \"$COUNTRY\"/" "$TARGET/services/Holidays.qml"
sed -i "s/readonly property int refreshDays: [0-9]*/readonly property int refreshDays: $REFRESH_DAYS/" "$TARGET/services/Holidays.qml"
case "$COUNTRY" in
    "")   echo "  ok:   holidays follow your timezone" ;;
    NONE) echo "  ok:   holidays off" ;;
    *)    echo "  ok:   holidays for $COUNTRY" ;;
esac
[ "$COUNTRY" = "NONE" ] || echo "  ok:   holidays refresh every $REFRESH_DAYS days"

echo
echo "Done. Restart the shell (log out and back in, or stop it and run 'caelestia shell')."
echo "Hover the clock on the bar to open it. To undo: ./uninstall.sh"
