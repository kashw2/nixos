pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import "."

// Current conditions plus 7-day/24-hour forecast, all from Open-Meteo.
// Location is a saved city (geocoded by Open-Meteo) or, if unset, the
// public IP's location from ipinfo.io.
Singleton {
    id: root

    // Lowercase description of the current WMO weather code, e.g. "light rain".
    property string condition: ""
    property int code: -1
    property string temp: ""
    property string locationName: ""
    // Each entry: { date, weatherCode, tempMax, tempMin, precipChance, windSpeed, windDir, humidity }
    property var forecast: []
    // Next 24 hours. Each entry: { time, hour, temp, weatherCode }
    property var hourly: []

    readonly property string iconType: weatherCodeToIconType(code)

    readonly property string customCity: store.city

    property bool effectsEnabled: true
    property string effectOverride: ""
    readonly property string effectType: {
        if (!effectsEnabled) return "none";
        if (effectOverride !== "") return effectOverride;
        if (code < 0) return "none";
        var t = weatherCodeToIconType(code);
        return t === "thunder" || t === "snow" || t === "rain" ? t : "none";
    }

    function cycleEffect() {
        var modes = ["", "none", "rain", "snow", "thunder"];
        effectOverride = modes[(modes.indexOf(effectOverride) + 1) % modes.length];
    }

    function setCity(name) {
        var trimmed = (name || "").trim();
        // Re-applying the same city still retries the fetch.
        if (trimmed === store.city) refetch();
        else store.city = trimmed;
    }

    function weatherCodeToIconType(code) {
        if (code === 0) return "sunny";
        if (code === 1 || code === 2) return "partlycloudy";
        if (code === 3) return "cloudy";
        if (code === 45 || code === 48) return "fog";
        if (code === 95 || code === 96 || code === 99) return "thunder";
        if ((code >= 71 && code <= 77) || code === 85 || code === 86) return "snow";
        if ((code >= 51 && code <= 67) || (code >= 80 && code <= 82)) return "rain";
        return "cloudy";
    }

    // WMO weather interpretation codes, as documented by Open-Meteo.
    function describeCode(code) {
        switch (code) {
        case 0: return "clear sky";
        case 1: return "mainly clear";
        case 2: return "partly cloudy";
        case 3: return "overcast";
        case 45: return "fog";
        case 48: return "rime fog";
        case 51: return "light drizzle";
        case 53: return "drizzle";
        case 55: return "dense drizzle";
        case 56: case 57: return "freezing drizzle";
        case 61: return "light rain";
        case 63: return "rain";
        case 65: return "heavy rain";
        case 66: case 67: return "freezing rain";
        case 71: return "light snow";
        case 73: return "snow";
        case 75: return "heavy snow";
        case 77: return "snow grains";
        case 80: return "light showers";
        case 81: return "showers";
        case 82: return "heavy showers";
        case 85: case 86: return "snow showers";
        case 95: return "thunderstorm";
        case 96: case 99: return "thunderstorm with hail";
        default: return "";
        }
    }

    function dayNameFor(dateStr) {
        var parts = dateStr.split("-");
        var dt = new Date(parseInt(parts[0]), parseInt(parts[1]) - 1, parseInt(parts[2]));
        return ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"][dt.getDay()];
    }

    function compassFor(deg) {
        if (deg === null || deg === undefined) return "";
        return ["N", "NE", "E", "SE", "S", "SW", "W", "NW"][Math.round(deg / 45) % 8];
    }

    // --- Persistence ---

    property bool initialised: false

    FileView {
        id: storeFile
        path: Quickshell.statePath("weather.json")
        printErrors: false
        onAdapterUpdated: writeAdapter()
        // Deferred: saving from inside the load handler confuses FileView's
        // operation tracking and logs a spurious warning.
        onLoaded: Qt.callLater(root.init, false)
        onLoadFailed: error => Qt.callLater(root.init, error === FileViewError.FileNotFound)

        JsonAdapter {
            id: store
            property string city: ""
        }
    }

    // Older versions saved the city as plain text here. Read once to migrate.
    FileView {
        id: legacyCityFile
        path: Quickshell.env("HOME") + "/.config/quickshell/weather-city"
        blockLoading: true
        printErrors: false
    }

    // Only migrate when no state file exists yet; otherwise a city the user
    // reset to "" would be restored from the old file on every start.
    function init(firstRun) {
        if (initialised) return;
        if (firstRun) {
            var legacy = legacyCityFile.text().trim();
            if (legacy !== "") store.city = legacy;
        }
        initialised = true;
        refetch();
    }

    Connections {
        target: store
        function onCityChanged() { if (root.initialised) root.refetch(); }
    }

    // --- Fetching ---

    // Bumped per fetch so a slow response for an old city can't overwrite a newer one.
    property int fetchGen: 0

    // Where forecasts are fetched for, { lat, lon, name }, or null until the
    // city is geocoded or the IP located. Kept between refreshes so those
    // lookups only rerun when the location changes or a fetch fails.
    property var place: null

    // Autologin starts the shell before the network is up. Retry a failed
    // fetch after 30 s, doubling up to 5 min, rather than leaving the weather
    // blank until the next 15-minute refresh.
    readonly property int minRetryDelay: 30 * 1000
    readonly property int maxRetryDelay: 5 * 60 * 1000
    property int retryDelay: minRetryDelay

    Timer {
        id: refreshTimer
        interval: 15 * 60 * 1000
        running: root.initialised
        repeat: true
        onTriggered: root.fetch()
    }

    Timer {
        id: retryTimer
        onTriggered: root.fetch()
    }

    // Fetch as soon as a network comes up rather than at the next retry. A
    // new network can mean a new public IP, so locate the IP afresh too.
    readonly property bool online: NetworkService.connectedNetwork !== null
        || NetworkService.ethernetConnected
    onOnlineChanged: {
        if (!online || !initialised) return;
        if (store.city === "") place = null;
        fetch();
    }

    // Clears what's shown, then fetches. Used when the location changes.
    function refetch() {
        condition = "";
        code = -1;
        temp = "";
        locationName = "";
        forecast = [];
        hourly = [];
        place = null;
        retryDelay = minRetryDelay;
        fetch();
    }

    function fetch() {
        var gen = ++fetchGen;
        retryTimer.stop();
        if (place) {
            fetchForecast(gen, place);
        } else if (store.city !== "") {
            getJson("https://geocoding-api.open-meteo.com/v1/search?count=1&name="
                    + encodeURIComponent(store.city), function (geo) {
                if (gen !== root.fetchGen) return;
                if (!geo) { root.fetchFailed(); return; }
                // An unknown city won't turn up by retrying sooner.
                if (!geo.results || geo.results.length === 0) return;
                var r = geo.results[0];
                root.fetchForecast(gen, { lat: r.latitude, lon: r.longitude, name: r.name || "" });
            });
        } else {
            getJson("https://ipinfo.io/json", function (info) {
                if (gen !== root.fetchGen) return;
                if (!info || !info.loc) { root.fetchFailed(); return; }
                var ll = info.loc.split(",");
                root.fetchForecast(gen, { lat: ll[0], lon: ll[1], name: info.city || "" });
            });
        }
    }

    // Look the location up again on the retry, which waits twice as long after
    // each further failure, up to maxRetryDelay.
    function fetchFailed() {
        place = null;
        retryTimer.interval = retryDelay;
        retryTimer.restart();
        retryDelay = Math.min(retryDelay * 2, maxRetryDelay);
    }

    function getJson(url, callback) {
        var xhr = new XMLHttpRequest();
        xhr.onreadystatechange = function () {
            if (xhr.readyState !== XMLHttpRequest.DONE) return;
            var data = null;
            if (xhr.status === 200) {
                try { data = JSON.parse(xhr.responseText); } catch (e) {}
            }
            callback(data);
        };
        xhr.open("GET", url);
        xhr.send();
    }

    function fetchForecast(gen, at) {
        getJson("https://api.open-meteo.com/v1/forecast?latitude=" + at.lat + "&longitude=" + at.lon
                + "&current=temperature_2m,weather_code"
                + "&daily=weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max,wind_speed_10m_max,wind_direction_10m_dominant"
                + "&hourly=relative_humidity_2m,temperature_2m,weather_code"
                + "&timezone=auto&forecast_days=7", function (data) {
            if (gen !== root.fetchGen) return;
            if (!data || !data.daily) { root.fetchFailed(); return; }
            root.place = at;
            root.retryDelay = root.minRetryDelay;
            // Back to the normal schedule, counted from this success.
            refreshTimer.restart();
            root.apply(data, at.name);
        });
    }

    function apply(parsed, city) {
        var d = parsed.daily;
        var h = parsed.hourly;

        // Aggregate hourly humidity into a daily mean keyed by date.
        var humByDate = {};
        if (h && h.time && h.relative_humidity_2m) {
            for (var hi = 0; hi < h.time.length; hi++) {
                var dk = h.time[hi].substring(0, 10);
                if (!humByDate[dk]) humByDate[dk] = { sum: 0, n: 0 };
                humByDate[dk].sum += h.relative_humidity_2m[hi];
                humByDate[dk].n += 1;
            }
        }

        var days = [];
        for (var i = 0; i < d.time.length; i++) {
            var bucket = humByDate[d.time[i]];
            days.push({
                date: d.time[i],
                weatherCode: d.weather_code[i],
                tempMax: Math.round(d.temperature_2m_max[i]),
                tempMin: Math.round(d.temperature_2m_min[i]),
                precipChance: d.precipitation_probability_max[i] != null ? d.precipitation_probability_max[i] : 0,
                windSpeed: d.wind_speed_10m_max && d.wind_speed_10m_max[i] != null ? Math.round(d.wind_speed_10m_max[i]) : null,
                windDir: d.wind_direction_10m_dominant && d.wind_direction_10m_dominant[i] != null ? d.wind_direction_10m_dominant[i] : null,
                humidity: bucket && bucket.n > 0 ? Math.round(bucket.sum / bucket.n) : null
            });
        }

        // Next 24 hours from now, for the hourly strip.
        var hours = [];
        if (h && h.time && h.temperature_2m) {
            var n = new Date();
            var p2 = function (v) { return (v < 10 ? "0" : "") + v; };
            var nowIso = n.getFullYear() + "-" + p2(n.getMonth() + 1) + "-"
                + p2(n.getDate()) + "T" + p2(n.getHours());
            var start = -1;
            for (var si = 0; si < h.time.length; si++) {
                if (h.time[si].substring(0, 13) >= nowIso) { start = si; break; }
            }
            if (start >= 0) {
                for (var oi = start; oi < Math.min(start + 24, h.time.length); oi++) {
                    hours.push({
                        time: h.time[oi],
                        hour: parseInt(h.time[oi].substring(11, 13)),
                        temp: Math.round(h.temperature_2m[oi]),
                        weatherCode: h.weather_code ? h.weather_code[oi] : 0
                    });
                }
            }
        }

        var cur = parsed.current;
        if (cur && cur.temperature_2m != null) temp = Math.round(cur.temperature_2m) + "°C";
        if (cur && cur.weather_code != null) {
            code = cur.weather_code;
            condition = describeCode(cur.weather_code);
        }
        locationName = city;
        forecast = days;
        hourly = hours;
    }
}
