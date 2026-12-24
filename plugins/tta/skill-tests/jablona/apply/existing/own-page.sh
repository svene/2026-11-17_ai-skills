#!/usr/bin/env bash
# own-page.sh <project-dir>: a static price list, served by Quarkus at a fixed URL, and a watched-resources setting,
# the key the patch sets too.
set -euo pipefail
r=$1/app-server/src/main/resources
mkdir -p "$r/META-INF/resources"
cat >"$r/META-INF/resources/price-list.html" <<'EOF'
<!doctype html>
<title>Prices</title>
<h1>Prices this week</h1>
<p>Pizza 12, Pasta 11</p>
EOF
printf 'opening-hours=11-23\n' >"$r/opening-hours.properties"
printf '\n# Our opening hours: restart dev mode when they change.\nquarkus.live-reload.watched-resources=opening-hours.properties\n' >>"$r/application.properties"
