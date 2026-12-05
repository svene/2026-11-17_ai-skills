# Playwright conformance check

For a tta project with `playwright=true`. Find every deviation, fix only what the user approves, and never commit. The reference for every comparison below is the reference render: what tta generates for this project's current Choices, `./ttaw target/tta/check --choices .tta-scaffolder.properties --non-interactive`, after `rm -rf target/tta/check` (tta refuses a non-empty directory; `target/` is git-ignored) (ignore its `.git`; it needs git `user.name` and `user.email`).

## 1. Run

In `e2e-playwright/`: `npm ci`, `npm run install:browsers`, `npm test`. A red test is a finding in itself; read its error and trace before walking the checklist. Done when the run result is recorded.

## 2. Collect findings

Walk the checklist over `e2e-playwright/`, the README and `.gitignore`. Every row is either a finding or confirmed clean; each finding names its file and line.

| Check | Severity |
|---|---|
| tta's `reservation` page (or with Kafka `order`) is present but its spec is missing: restore it from the reference render | major |
| `readyURL` in `server.ts` names a route that no longer exists | major |
| `retries` above 0 anywhere, CI included (`process.env.CI ? 2 : 0` is a finding: a retry hides a flaky test), or a `waitForTimeout` in a spec | major |
| `webServer` missing, or the jar mode reuses an existing server | major |
| ports or the readiness URL written outside `server.ts` | minor |
| `@playwright/test` not pinned to an exact version | minor |
| `actionTimeout`, `screenshot: "only-on-failure"` or `trace: "retain-on-failure"` missing | minor |
| a `-D` flag in `appFlags` without a comment saying why | minor |
| a spec locating by CSS or XPath where a role, label or text would do | minor |
| an htmx action whose `waitForResponse` starts after the action instead of in `Promise.all` with it, or an unanchored `/uiroute/` match | minor |
| a spec asserting on data another test or a rerun can change, without a unique run ID | minor |
| `node_modules/`, `test-results/`, `playwright-report/` not git-ignored, or committed | minor |
| the README's `## Architecture` section lacks the development.md#end-to-end-tests link, or points at another commit than the reference render's | minor |
| a page of the user's own without a spec | minor |

Done when every checklist row is marked either finding or clean.

## 3. Report and fix

Show the findings grouped by severity, each with a file reference and the fix. The fix is that piece from the reference render, adapted to the user's changes. Ask which to fix. Apply the approved fixes, then run `npm test` again. Done when the approved fixes are applied and the suite is green.
