#!/bin/sh
# Asks Open-Meteo for the weather: weather.sh <latitude> <longitude> <file for the answer>
# Exit code: 0 there is an answer, 3 Wi-Fi is off, anything else: no answer. It never turns Wi-Fi on, and always checks certificates.
[ "$(lipc-get-prop com.lab126.wifid cmState 2>/dev/null)" = CONNECTED ] || exit 3
curl -q -s -S -f --max-time 10 -o "$3.new" \
    "https://api.open-meteo.com/v1/forecast?latitude=$1&longitude=$2&current=temperature_2m,weather_code,is_day&daily=temperature_2m_max,temperature_2m_min&timezone=auto&forecast_days=1" &&
    mv "$3.new" "$3"
