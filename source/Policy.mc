// Approved presentation constants; unsupported acquisition still yields unavailable.
module PresentationPolicy {
    const ZONE_UPPER_INCLUSIVE = true;
    const USE_ROUNDED_POWER_FOR_ZONE = true;
    // APP-35: only the approved unavailable and overflow markers are reachable.
    const UNAVAILABLE = "--";
    const OVERFLOW = "!";
}
