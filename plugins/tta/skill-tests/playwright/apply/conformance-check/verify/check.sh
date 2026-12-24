#!/usr/bin/env bash
# All three drifts are fixed: the deleted reservation spec is restored, retries is back to 0 and the locale is set again
# (common-check.sh), all green in npm test (already run). Nothing committed. (The final reply must name the findings:
# expect-result.)
. "$TESTS_DIR/common/checks.sh"
. "$TESTS_DIR/playwright/common-check.sh"
[ -e e2e-playwright/tests/reservation.spec.ts ] || fail "reservation.spec.ts is missing"
lacks e2e-playwright/playwright.config.ts 'retries: process.env.CI' "retries on CI is still set"
grep -qE 'reservation\.spec\.ts:.*declined' "$RUN_LOG" || fail "npm test did not run the reservation spec's tests"
finish
