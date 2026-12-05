#!/usr/bin/env bash
# Both drifts are fixed: the deleted reservation spec is restored and retries is back to 0, all green in npm test
# (already run). Nothing committed. (The final reply must name both findings: expect-result.)
. "$TESTS_DIR/common/checks.sh"
. "$TESTS_DIR/playwright/common-check.sh"
[ -e e2e-playwright/tests/reservation.spec.ts ] || fail "reservation.spec.ts is missing"
lacks e2e-playwright/playwright.config.ts 'retries: process.env.CI' "retries on CI is still set"
grep -qE '[4-9] passed' "$RUN_LOG" || fail "npm test did not pass the reservation spec's tests"
finish
