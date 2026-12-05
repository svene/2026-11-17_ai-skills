#!/usr/bin/env bash
set -euo pipefail
f=$1/inbound-http-json-vm/src/main/java/org/acme/shop/feature/reservation/reservation-form.ts
grep -q '>Persons</label>' "$f"
sed -i 's|>Persons</label>|>Guests</label>|' "$f"
cd "$1" && git commit -qam "Call them guests"
