# Sourced by every case's check.sh after common/checks.sh: the structure of e2e-playwright/. verify (already run)
# proved npm test green.
m=e2e-playwright
for f in package.json package-lock.json tsconfig.json playwright.config.ts server.ts global-setup.ts .gitignore; do
  [ -e "$m/$f" ] || fail "missing $m/$f"
done
has $m/package.json '"@playwright/test": "[0-9][0-9.]*"' "@playwright/test is not pinned exactly"
has $m/playwright.config.ts 'retries: 0' "retries is not 0"
has $m/playwright.config.ts '^\s*locale: "en-US"' "the locale is not set to en-US"
has $m/playwright.config.ts '^\s*workers: 1,' "workers is not 1"
for s in reservation order navigation push-channel error-banner language new-version dev-reload; do
  [ -e "$m/tests/$s.spec.ts" ] || fail "missing $m/tests/$s.spec.ts"
done
has $m/server.ts 'DEV_PORT = 8080;' "the dev port is not 8080"
[ -z "$(git status --porcelain -- $m/node_modules $m/test-results $m/playwright-report)" ] || fail "installed or report files are not ignored"
[ "$(grep -c 'Playwright end-to-end tests' README.md)" -eq 1 ] || fail "the README needs exactly one Playwright link"
awk '/^## Architecture$/{s=1;next} /^#/{s=0} s' README.md | grep -q '2026-12-06_tta/blob/main/docs/techniques/e2e-testing/README\.md' \
  || fail "the Playwright link to tta's docs/techniques/e2e-testing/README.md is not in ## Architecture"
grep -qE '[0-9]+ passed' "$RUN_LOG" || fail "npm test passed nothing"
grep -qE '[0-9]+ failed' "$RUN_LOG" && fail "npm test failed"
choice playwright true
no_commit
no_leftovers
