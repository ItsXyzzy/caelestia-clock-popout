pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Caelestia
import qs.utils

// Public holidays for the calendar, from date.nager.at (free, no key). The country
// comes from the system timezone picked at install (Europe/Dublin -> IE), which is
// more reliable than the language setting, since lots of people run en_US anywhere.
// The locale's region is the fallback. Results are cached per year in the state dir.
Singleton {
    id: root

    // Set a two-letter code here (or with the installer's --country) to skip detection,
    // or "NONE" to turn holidays off.
    readonly property string countryOverride: ""
    readonly property bool disabled: countryOverride === "NONE"

    property string country: disabled ? "" : countryOverride
    // "yyyy-MM-dd" -> holiday name, for every cached year
    property var byDate: ({})
    property var years: ({})
    property bool loaded

    function nameFor(d: date): string {
        return byDate[Qt.formatDate(d, "yyyy-MM-dd")] ?? "";
    }

    // The next holiday from today, or null.
    function next(): var {
        const today = Qt.formatDate(new Date(), "yyyy-MM-dd");
        const keys = Object.keys(byDate).filter(k => k >= today).sort();
        return keys.length > 0 ? {
            date: new Date(keys[0] + "T00:00:00"),
            name: byDate[keys[0]]
        } : null;
    }

    function ensureYear(year: int): void {
        if (!loaded || !country || years[year] !== undefined || pending.includes(year))
            return;
        pending.push(year);

        Requests.get(`https://date.nager.at/api/v3/PublicHolidays/${year}/${country}`, text => {
            pending.splice(pending.indexOf(year), 1);
            let list;
            try {
                list = JSON.parse(text);
            } catch (e) {
                // Unsupported country or offline. Remember the miss so we don't retry every hover.
                list = [];
            }

            const english = Qt.locale().name.startsWith("en");
            // Nationwide ones only; regional holidays would be wrong for most of the country.
            const days = (Array.isArray(list) ? list : []).filter(h => h.global !== false).map(h => ({
                        date: h.date,
                        name: english ? h.name : (h.localName || h.name)
                    }));

            const y = Object.assign({}, root.years);
            y[year] = days;
            root.years = y;
            root.rebuild();
            root.save();
        });
    }

    property var pending: []

    function rebuild(): void {
        const map = {};
        for (const y in years)
            for (const h of years[y])
                map[h.date] = h.name;
        byDate = map;
    }

    function save(): void {
        storage.setText(JSON.stringify({
            country: country,
            years: years
        }));
    }

    function setCountry(code: string): void {
        code = (code || "").toUpperCase();
        if (!/^[A-Z]{2}$/.test(code)) {
            // Fall back to the locale's region, e.g. en_IE -> IE.
            code = (Qt.locale().name.split("_")[1] || "").toUpperCase();
        }
        if (!/^[A-Z]{2}$/.test(code))
            return;
        if (code !== country) {
            // Moved country (or changed timezone): the cache is for the wrong place.
            years = {};
            byDate = {};
        }
        country = code;
        const now = new Date().getFullYear();
        ensureYear(now);
        ensureYear(now + 1);
    }

    Process {
        id: detect

        // Timezone -> country via the tzdata table that ships with every distro.
        command: ["sh", "-c", "tz=$(timedatectl show -p Timezone --value 2>/dev/null); [ -n \"$tz\" ] || tz=$(readlink -f /etc/localtime | sed 's|.*/zoneinfo/||'); for f in /usr/share/zoneinfo/zone.tab /usr/share/zoneinfo/zone1970.tab; do [ -f \"$f\" ] && awk -F'\\t' -v tz=\"$tz\" '$3==tz { split($1, c, \",\"); print c[1]; exit }' \"$f\" && break; done"]
        stdout: StdioCollector {
            onStreamFinished: root.setCountry(text.trim().split("\n")[0])
        }
    }

    FileView {
        id: storage

        printErrors: false
        path: `${Paths.state}/holidays.json`
        onLoaded: {
            if (root.disabled) {
                root.loaded = true;
                return;
            }
            try {
                const d = JSON.parse(text());
                root.country = root.countryOverride || d.country || "";
                root.years = d.years ?? {};
                root.rebuild();
            } catch (e) {}
            root.loaded = true;
            root.start();
        }
        onLoadFailed: {
            root.loaded = true;
            root.start();
        }
    }

    function start(): void {
        if (disabled)
            return;
        if (countryOverride)
            setCountry(countryOverride);
        else
            detect.running = true;
    }
}
