#!/usr/bin/env bash
# drift.sh <project-dir>: retries on CI, and no explicit locale, in the generated config.
set -euo pipefail
f=$1/e2e-playwright/playwright.config.ts
grep -q '^\s*retries: 0,$' "$f"
grep -q '^\s*locale: "en-US",$' "$f"
sed -i -e 's|retries: 0,|retries: process.env.CI ? 2 : 0,|' \
  -e '/The specs read English texts, whatever the language of the machine\./d' -e '/^\s*locale: "en-US",$/d' "$f"
