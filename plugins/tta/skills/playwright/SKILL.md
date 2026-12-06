---
name: playwright
description: Add Playwright browser tests to a Quarkus project made by the tta Scaffolder with the htmx-hono frontend, by applying the patch from `./ttaw diff --add playwright` to the user's code with judgment. Gives e2e-playwright/, a TypeScript @playwright/test project that builds and starts the app (packaged jar or quarkus:dev) and drives Chromium against it. Use when the user asks for Playwright, end-to-end or browser tests, a new e2e spec, or a Playwright conformance check in a tta project.
---

# Playwright end-to-end tests

Adds tta's playwright Technique to a project that tta generated, keeping every change the user has made since, and keeps the technique there. tta's templates are the only source of the code; this skill fetches them as a patch for exactly this project, applies it, and does the part a patch can't: specs for pages the user renamed or deleted, test data that clashes with the user's rules, and a report of what that changed.

Unit and `@QuarkusTest` tests stay where they are; the Playwright suite owns everything only a browser can see: what htmx swaps, which request fires, what the user reads.

Arguments: `$ARGUMENTS`

## The technique

The technique is defined in the tta repo: [docs/techniques/e2e-testing/README.md](https://github.com/svene/2026-12-06_tta/blob/main/docs/techniques/e2e-testing/README.md) for the rules and why, [docs/techniques/e2e-testing/quarkus.md](https://github.com/svene/2026-12-06_tta/blob/main/docs/techniques/e2e-testing/quarkus.md) for the Quarkus setup. This section is what tta generates.

**`e2e-playwright/`** is its own npm project at the project root, next to the Maven modules, run with `npm test`. Maven does not run it: `./mvnw verify` stays fast and needs no browser. (`frontend-maven-plugin` could run it in `integration-test`; set that up only when the user asks.)

| File | Role |
|---|---|
| `package.json`, `package-lock.json` | `@playwright/test` pinned exactly, `test`, `test:headed`, `install:browsers` (Chromium only) |
| `server.ts` | `E2E_SERVER` → `mode`, `baseURL`, `readyURL`: one place for ports and the readiness path |
| `playwright.config.ts` | `webServer` per mode, `retries: 0`, `actionTimeout: 3_000`, screenshot and trace on failure; `appFlags` for `-D` flags |
| `global-setup.ts` | dev mode only: absorbs a reused dev server's live reload before the first test |
| `tests/*.spec.ts` | one spec per page or flow: `reservation.spec.ts`, and with Kafka `order.spec.ts` |

**The server**, chosen by `E2E_SERVER`:
- **`jar`**: `./mvnw package -DskipTests`, then `java -jar app-server/target/quarkus-app/quarkus-run.jar` on port 8089, never reused. Every run gets a fresh app and fresh seed data, and a dev server on 8080 is left alone. The default without Kafka.
- **`dev`**: `./mvnw install -DskipTests`, then `quarkus:dev -pl app-server` on the dev port, reused outside CI. Needed when the app relies on Dev Services (a broker or database with no prod connection): the packaged jar runs the prod profile and cannot start without one. The default with Kafka.

**Specs** follow [references/writing-specs.md](references/writing-specs.md): role-based locators, web-first assertions, data that survives a rerun, and the htmx patterns.

## Inputs

| Input | Default |
|---|---|
| project directory | the current directory |

**Never commit.** The changes are left for the user to review.

## Steps

1. **Check the precondition.** The project root must have `./ttaw` and `.tta-scaffolder.properties`. If either is missing, stop: the project was not made by the tta Scaffolder (0.6.0 or later). Tell the user to generate a project with tta and move their code into it; other projects are not supported. Nothing is changed. Windows is not supported (`ttaw` is a POSIX shell script). The suite needs a system Node with `npm`; without one, stop and say so.

   Then read `.tta-scaffolder.properties`:
   - `playwright=true`: the technique is there already. For a spec for a page or flow, follow [references/writing-specs.md](references/writing-specs.md); otherwise run the conformance check ([references/conformance-check.md](references/conformance-check.md)).
   - `htmx-hono` not `true`: the suite tests that UI. Offer to add both together (`--add htmx-hono,playwright` in step 2, and the htmx-hono skill's step 3 for its part of the patch), or stop.
   - Otherwise go on.
2. **Get the reference patch.** Ask the user to commit or stash first if the working tree is not clean, so the result can be reviewed as one diff. Then:
   ```sh
   rm -rf target/tta
   mkdir -p target/tta
   ./ttaw diff --add playwright --target target/tta/render > target/tta/playwright.patch
   ```
   `target/tta/` is scratch inside the project: `target/` is git-ignored, and nothing is written outside the project. It starts empty because tta refuses a non-empty directory. Keep it until step 6's report is written (step 4 compares against the reference render in it), then delete it.
   Exit 2 is a usage error (for example, playwright is already present): show the message and stop. Exit 1: show the error and stop. A missing JBang means the user has to install it (<https://www.jbang.dev>). Done when the patch is written. Read it whole before applying it.
3. **Apply it with judgment.** Before applying, render what tta generates for the current Choices (`./ttaw target/tta/ref --choices .tta-scaffolder.properties --non-interactive`; ignore its `.git`), and compare every file the patch changes with its copy there, so you know what the user changed.
   - `git apply --3way target/tta/playwright.patch` merges where it can; resolve the rest by hand so the result has both the user's edits and the Technique's. Copy `e2e-playwright/package-lock.json` from `target/tta/render` instead of patching it.
   - **Renamed or deleted pages.** The specs drive tta's pages by heading, label and `/uiroute/<Name>`. If the user renamed the `reservation` or `order` page, its route or its labels, adapt the spec to them, and change `readyURL` in `server.ts` if it names a route that no longer exists. For a slice the user deleted, leave its spec out and say so; if `ReservationPage` is gone, `readyURL` points at a page that answers 2xx (ask if none is obvious).
   - **Test data that clashes with a user rule.** The specs use values valid by tta's rules (`reservation.spec.ts` adds 3 persons, sends `many` for the number error). Where a rule the user added makes such a value invalid, change the value to one valid under that rule. Do not weaken the rule to make a spec pass.
   - **The user's own pages** (a `customer` page) get no spec from the patch. Offer one at the end ([references/writing-specs.md](references/writing-specs.md)).
   - Watch the shared files the user may have edited: `README.md` (the Playwright link to tta's `docs/techniques/e2e-testing/README.md` in `## Architecture`; keep the user's sections), `.gitignore`. If the user set `quarkus.http.port` for dev, align `DEV_PORT` in `server.ts`.
   - Apply the `.tta-scaffolder.properties` hunk (`playwright=true`), so the recorded Choices stay right.

   Done when no conflict markers or `*.rej` files are left.
4. **Check conformance.** Go through the 14 rows of the checklist below against the changed project, one by one. Check the rows by hand, except in a project from tta 0.7 or later (`scaffolder-version` in `.tta-scaffolder.properties`) that has `PlaywrightConventionsTest` in `app-server/src/test/java/`, not `@Disabled`: there `./mvnw verify` checks the rows marked in the Build column. Give a `yes` row the verdict `build` (`| <#> | <check, shortened> | build |`); step 5's green build confirms it, and a test that fails there is a finding, fixed like any other. Check the by-hand part of a `part` row and give it `clean` or `finding`. Where a row compares files, compare with the reference render in `target/tta/ref` (render it with `./ttaw target/tta/ref --choices .tta-scaffolder.properties --non-interactive` if it is not there yet). Fix a finding in what this skill added or merged now; leave a finding in the user's own code for the report. The output of this step is the filled-in table: one line per row, `| <#> | <check, shortened> | clean |` (also for a row that does not apply), or `| <#> | <check, shortened> | finding (<severity>): <file:line>, fixed / left for the user |`. Done when the table has all 14 rows, each `clean`, `finding` or `build`, and no major finding is left in what this skill changed.

   | # | Check | Severity | Build (tta ≥ 0.7) |
   |---|---|---|---|
   | 1 | tta's `reservation` page (or with Kafka `order`) is present but its spec is missing: restore it from the reference render | major | yes |
   | 2 | `readyURL` in `server.ts` names a route that no longer exists | major | yes |
   | 3 | `retries` above 0 anywhere, CI included (`process.env.CI ? 2 : 0` is a finding: a retry hides a flaky test), or a `waitForTimeout` in a spec | major | yes |
   | 4 | `webServer` missing, or the jar mode reuses an existing server | major | yes |
   | 5 | ports or the readiness URL written outside `server.ts` | minor | yes |
   | 6 | `@playwright/test` not pinned to an exact version | minor | yes |
   | 7 | `actionTimeout`, `screenshot: "only-on-failure"` or `trace: "retain-on-failure"` missing | minor | yes |
   | 8 | a `-D` flag in `appFlags` without a comment saying why | minor | — |
   | 9 | a spec locating by CSS or XPath where a role, label or text would do | minor | — |
   | 10 | an htmx action whose `waitForResponse` starts after the action instead of in `Promise.all` with it, or an unanchored `/uiroute/` match | minor | yes |
   | 11 | a spec asserting on data another test or a rerun can change, without a unique run ID | minor | — |
   | 12 | `node_modules/`, `test-results/`, `playwright-report/` not git-ignored, or committed | minor | part: not git-ignored; by hand: committed |
   | 13 | the README's `## Architecture` section lacks the link to tta's `docs/techniques/e2e-testing/README.md`, or points elsewhere than the reference render's | minor | part: the link; by hand: elsewhere than the reference render's |
   | 14 | a page of the user's own without a spec | minor | yes |
5. **Verify.** Run `./mvnw verify`, then in `e2e-playwright/`: `npm ci`, `npm run install:browsers`, `npm test`. The first `npm test` builds the whole project before the browser starts; with Kafka it starts `quarkus:dev` and needs Docker. It also checks the fixes from step 4. Done when all exit 0. A red spec is either a page the user changed (adapt the spec) or a real bug the suite found (report it, don't hide it): decide which, and say so.
6. **Report:**
   - the conformance check: the filled-in table from step 4, all 14 rows, as it is;
   - what was added: `e2e-playwright/` and its files (the table above), the specs, the README link;
   - what was adapted: each spec changed for a renamed page or a user rule, each spec left out for a deleted slice, every file where the patch did not apply as is;
   - how to run it: `npm test`, `npm run test:headed`, and `E2E_SERVER=dev` or `E2E_SERVER=jar` for the other mode;
   - the user's own pages without a spec, and the offer to write one.
