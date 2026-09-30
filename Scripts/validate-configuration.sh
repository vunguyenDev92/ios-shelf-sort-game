#!/bin/sh
set -eu

configuration_name="${CONFIGURATION:-Development}"

if [ "$configuration_name" != "Production" ]; then
    exit 0
fi

fail() {
    printf '%s\n' "error: $1" >&2
    exit 1
}

require_value() {
    setting_name="$1"
    setting_value="$2"

    if [ -z "$setting_value" ]; then
        fail "${setting_name} is required when its Production integration is enabled."
    fi
}

reject_ad_placeholder() {
    setting_name="$1"
    setting_value="$2"

    case "$setting_value" in
        ca-app-pub-3940256099942544*|ca-app-pub-0000000000000000*)
            fail "${setting_name} still contains a test or placeholder identifier for Production."
            ;;
    esac
}

if [ "${ADVERTISING_ENABLED:-NO}" = "YES" ]; then
    require_value "ADMOB_APPLICATION_ID" "${ADMOB_APPLICATION_ID:-}"
    require_value "ADMOB_BANNER_UNIT_ID" "${ADMOB_BANNER_UNIT_ID:-}"
    require_value "ADMOB_INTERSTITIAL_UNIT_ID" "${ADMOB_INTERSTITIAL_UNIT_ID:-}"
    require_value "ADMOB_REWARDED_UNIT_ID" "${ADMOB_REWARDED_UNIT_ID:-}"

    reject_ad_placeholder "ADMOB_APPLICATION_ID" "$ADMOB_APPLICATION_ID"
    reject_ad_placeholder "ADMOB_BANNER_UNIT_ID" "$ADMOB_BANNER_UNIT_ID"
    reject_ad_placeholder "ADMOB_INTERSTITIAL_UNIT_ID" "$ADMOB_INTERSTITIAL_UNIT_ID"
    reject_ad_placeholder "ADMOB_REWARDED_UNIT_ID" "$ADMOB_REWARDED_UNIT_ID"
fi

if [ "${TRACKING_ENABLED:-NO}" = "YES" ]; then
    require_value "TRACKING_USAGE_DESCRIPTION" "${TRACKING_USAGE_DESCRIPTION:-}"
fi

printf '%s\n' "Production configuration validation passed."
