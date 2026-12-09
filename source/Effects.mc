using Toybox.Math;
using Toybox.Lang;
// DVS-29 uses the canonical rounded grade; DVS-34 uses raw Celsius.
module Effects {
    const ZONE_COLORS=["blue","green","yellow","orange","red"];
    function hasCustomBackground(id) {
        return "grade".equals(id) || "temperature".equals(id) ||
            "current_heart_rate".equals(id) || "average_heart_rate".equals(id) || "heart_rate_3s".equals(id) ||
            "current_power".equals(id) || "average_power".equals(id) || "power_3s".equals(id) ||
            "lap_heart_rate".equals(id) || "lap_power".equals(id) || "current_cadence".equals(id) ||
            "average_cadence".equals(id) || "lap_cadence".equals(id) || "heart_rate_zone".equals(id) || "power_zone".equals(id);
    }
    function gradeBand(g) {
        if (!Numeric.finite(g)) { return null; }
        if (g <= -3) { return "dark_green"; }
        if (g <= 0) { return "green"; } if (g <= 3) { return "blue"; }
        if (g <= 6) { return "yellow"; } if (g <= 9) { return "orange"; }
        if (g <= 15) { return "red"; } if (g <= 20) { return "dark_red"; }
        return "black";
    }
    function temperatureBand(c) {
        if (!Numeric.finite(c)) { return null; }
        if (c <= -10) { return "blue"; } if (c <= 0) { return "cyan"; }
        if (c <= 10) { return "white"; } if (c <= 20) { return "green"; }
        if (c <= 30) { return "yellow"; } return "red";
    }
    function horizonAngle(g) { return Numeric.finite(g) ? Numeric.clamp(2.0 * g, -45.0, 45.0) : null; }
    function zoneColor(zone) {
        if (!(zone instanceof Lang.Number) || zone < 1) { return null; }
        return zone>=7?"dark_magenta":(zone==6?"magenta":ZONE_COLORS[zone-1]);
    }
    // Zone equality requires a reviewed policy; no inferred FTP thresholds.
    function zone(value, thresholds, upperInclusive) {
        if (!Numeric.finite(value) || !(thresholds instanceof Lang.Array) || thresholds.size() < 2 || upperInclusive == null) { return null; }
        for (var i = 0; i < thresholds.size(); i += 1) {
            if (!Numeric.finite(thresholds[i]) || thresholds[i]<0 || (i > 0 && thresholds[i] <= thresholds[i-1])) { return null; }
        }
        if (value < thresholds[0] || value > thresholds[thresholds.size()-1]) { return null; }
        for (var j = 1; j < thresholds.size(); j += 1) {
            if ((upperInclusive && value <= thresholds[j]) || (!upperInclusive && value < thresholds[j])) { return j; }
        }
        return thresholds.size()-1;
    }
}
