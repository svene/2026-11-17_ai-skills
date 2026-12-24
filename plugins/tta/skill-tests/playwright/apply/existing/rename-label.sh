#!/usr/bin/env bash
set -euo pipefail
f=$1/inbound-http-json-vm/src/main/messages/en.json
grep -q '"reservation.form.persons": "Persons"' "$f"
sed -i 's|"reservation.form.persons": "Persons"|"reservation.form.persons": "Guests"|' "$f"
cd "$1" && git commit -qam "Call them guests"
