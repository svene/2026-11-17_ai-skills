---
name: playwright
description: Add Playwright browser tests to a Quarkus project made by the tta Scaffolder with an HTML UI (htmx-hono, hono-in-front, hono-behind or jablona), by applying the patch from `./ttaw diff --add playwright` to the user's code with judgment. Gives e2e-playwright/, a TypeScript @playwright/test project that builds and starts the app (packaged jar or quarkus:dev, with its Front or Render server) and drives Chromium against it. Use when the user asks for Playwright, end-to-end or browser tests, a new e2e spec, or a Playwright conformance check in a tta project.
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
| `server.ts` | `E2E_SERVER` → `mode`, `E2E_PORT` → `port`, `baseURL`, `readyURL`: one place for ports and readiness URLs |
| `playwright.config.ts` | `webServer` per mode, `retries: 0`, `workers: 1`, `locale: "en-US"`, `actionTimeout: 3_000`, screenshot and trace on failure; `appFlags` for `-D` flags (`-Drestaurant.confirm-delay=1s`) |
| `global-setup.ts` | dev mode only: absorbs a reused dev server's live reload before the first test |
| `tests/restaurant.ts` | what the specs share: `openRestaurant`, `openPage`, `requestTable`, `seatGuests`, `freeAllTables` |
| `tests/*.spec.ts` | one spec per feature slice with a page, and one per flow |

**The pages** are Restaurant (`/restaurant`, the default page) and Tables (`/tables`) of the `reservation` slice, and Kitchen (`/kitchen`) of the `order` slice. Both slices are there with and without Kafka.

| Spec | Covers |
|---|---|
| `reservation.spec.ts` | form and Field constraints, a request that waits and is then seated or declined, guests leaving, the history |
| `order.spec.ts` | orders at a table and in the Kitchen; with Kafka also "sent", then "in the kitchen" |
| `navigation.spec.ts` | Page URLs, the Menu, back, forward and reload, one push channel across them, a page that fails to load; with a server-rendered UI also `401` and `403` |
| `push-channel.spec.ts` | the catch-up after the channel was down (`ChannelOpened`), the retry of the first connect, one stream only, the request that bypasses the HTTP cache (Firefox) |
| `error-banner.spec.ts` | a 5xx shows the banner and swaps nothing |
| `language.spec.ts` | one translated language (German): the browser's language, the switcher, a plural and a time |
| `new-version.spec.ts` | htmx-hono only: an answer with another Bundle version (`TTA-Bundle`) reloads the page once, then shows the banner |
| `dev-reload.spec.ts` | production sends no `DevReload`; in dev mode a rebuilt bundle reloads the page (htmx-hono: the spec touches the built shell, `target/classes/shell/index.html`) |

**One test at a time.** The five tables live in the app's memory and every test shares them, so the suite runs with `workers: 1`, and a test that needs a free table starts with `freeAllTables(page)`.

**English texts.** The specs find elements by their English texts, so the config sets `locale: "en-US"` instead of relying on the machine. Only `language.spec.ts` runs in another language; a further language needs no spec.

**The server**, chosen by `E2E_SERVER`:
- **`jar`**: `./mvnw package -DskipTests`, then `java -jar app-server/target/quarkus-app/quarkus-run.jar`, with the browser on port 8089, never reused. Every run gets a fresh app and fresh seed data, and a running dev server is left alone. The default without Kafka.
- **`dev`**: `./mvnw install -DskipTests`, then `quarkus:dev -pl app-server`, reused outside CI. Needed when the app relies on Dev Services (a broker or database with no prod connection): the packaged jar runs the prod profile and cannot start without one. The default with Kafka.

`E2E_PORT` moves the port the browser uses, in either mode. What runs depends on the project's UI (`ui` in `.tta-scaffolder.properties`):

| UI | Servers | Browser's port (jar / dev) | Second port (jar / dev) | `readyURL` |
|---|---|---|---|---|
| `htmx-hono` | Quarkus | Quarkus, 8089 / 8080 | none | the component route `/uiroute/RestaurantPage` |
| `hono-in-front` | Quarkus, then the Front server `ui-hono`; the specs run through the Front server | Front server, 8089 / 3000 | Quarkus, 8090 / 8080: `E2E_QUARKUS_PORT` | the Page URL `/restaurant`; `upstreamReadyURL` for Quarkus |
| `hono-behind` | the Render server `ui-hono`, then Quarkus; dev mode builds with `package` and runs `quarkus:dev -pl app-server -am` | Quarkus, 8089 / 8080 | Render server, 8090 / 3000: `E2E_RENDER_PORT` | the Page URL `/restaurant`; `renderReadyURL` for the Render server |
| `jablona` | Quarkus; dev mode is `./mvnw compile quarkus:dev -pl app-server -am`, because Maven generates the texts and the templates' classes | Quarkus, 8089 / 8080 | none | the Page URL `/restaurant` |

**Specs** follow [references/writing-specs.md](references/writing-specs.md): role-based locators, web-first assertions, data that survives a rerun, the htmx patterns and the push channel.

## Inputs

| Input | Default |
|---|---|
| project directory | the current directory |

**Never commit.** The changes are left for the user to review.

## Steps

1. **Check the precondition.** The project root must have `./ttaw` and `.tta-scaffolder.properties`. If either is missing, stop: the project was not made by the tta Scaffolder (0.6.0 or later). Tell the user to generate a project with tta and move their code into it; other projects are not supported. Nothing is changed. Windows is not supported (`ttaw` is a POSIX shell script). The suite needs a system Node with `npm`; without one, stop and say so.

   Then read `.tta-scaffolder.properties`:
   - `playwright=true`: the technique is there already. For a spec for a page or flow, follow [references/writing-specs.md](references/writing-specs.md); otherwise run the conformance check ([references/conformance-check.md](references/conformance-check.md)).
   - `ui=none` (before tta 2.0: no UI key is `true`): the suite needs an HTML UI, and tta refuses `playwright` without one. Offer to add htmx-hono with it (`--add htmx-hono,playwright` in step 2, and the htmx-hono skill's step 3 for its part of the patch), or stop.
   - any other `ui` (before tta 2.0: `<ui>=true`, such as `htmx-hono=true`): go on. The patch is made for that UI; don't change it to another one's servers or specs.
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
   - **Renamed or deleted pages.** The specs drive tta's pages by heading, label, Page URL and `/uiroute/<Name>`. The texts are in the Message catalog (`en.json`), not in the templates: compare it with its copy in `target/tta/ref` to find renamed labels, and `de.json` for `language.spec.ts`. If the user renamed a page, its URL, its route or its labels, adapt every spec that uses them, `restaurant.ts` first, because all specs go through it. Change `readyURL` in `server.ts` if it names a page or route that no longer exists. For a slice the user deleted, leave its spec out and say so. The flow specs use the `reservation` and `order` pages too: move them to pages the user has, or leave out the tests that have nothing left to test. If the Restaurant page is gone, `readyURL` points at another one that answers 2xx (ask if none is obvious).
   - **Languages.** `language.spec.ts` uses German. If the user deleted `de.json`, change the spec to a language the project has, or leave it out if English is the only one. Don't add a spec per language.
   - **Test data that clashes with a user rule.** The specs use values valid by tta's rules (names like `Miller 1766570000000`, 1 to 4 persons, and 7 persons for a request no table can seat). Where a rule the user added makes such a value invalid, change the value to one valid under that rule. If no valid value is left for a case (at most 6 persons, so nothing is too large for every table), leave that test out and say so. Do not weaken the rule to make a spec pass.
   - **The user's own pages** (a `customer` page) get no spec from the patch. Offer one at the end ([references/writing-specs.md](references/writing-specs.md)).
   - Watch the shared files the user may have edited: `README.md` (the Playwright link to tta's `docs/techniques/e2e-testing/README.md` in `## Architecture`; keep the user's sections), `.gitignore`. If the user set `quarkus.http.port` for dev, align the port Quarkus has in dev mode in `server.ts` (`DEV_PORT`, with hono-in-front `QUARKUS_DEV_PORT`).
   - Apply the `.tta-scaffolder.properties` hunk (`playwright=true`), so the recorded Choices stay right.

   Done when no conflict markers or `*.rej` files are left.
4. **Check conformance.** Go through the 17 rows of the checklist below against the changed project, one by one. Check the rows by hand, except in a project from tta 0.7 or later (`scaffolder-version` in `.tta-scaffolder.properties`) that has `PlaywrightConventionsTest` in `app-server/src/test/java/`, not `@Disabled`: there `./mvnw verify` checks the rows marked in the Build column. Give a `yes` row the verdict `build` (`| <#> | <check, shortened> | build |`); step 5's green build confirms it, and a test that fails there is a finding, fixed like any other. Check the by-hand part of a `part` row and give it `clean` or `finding`. Where a row compares files, compare with the reference render in `target/tta/ref` (render it with `./ttaw target/tta/ref --choices .tta-scaffolder.properties --non-interactive` if it is not there yet). Fix a finding in what this skill added or merged now; leave a finding in the user's own code for the report. The output of this step is the filled-in table: one line per row, `| <#> | <check, shortened> | clean |` (also for a row that does not apply), or `| <#> | <check, shortened> | finding (<severity>): <file:line>, fixed / left for the user |`. Done when the table has all 17 rows, each `clean`, `finding` or `build`, and no major finding is left in what this skill changed.

   | # | Check | Severity | Build (tta ≥ 0.7) |
   |---|---|---|---|
   | 1 | a page of tta's `reservation` or `order` slice is present but the slice's spec is missing: restore it from the reference render | major | yes |
   | 2 | `readyURL` in `server.ts` (with hono-in-front also `upstreamReadyURL`) names a page or route that no longer exists | major | yes |
   | 3 | `retries` above 0 anywhere, CI included (`process.env.CI ? 2 : 0` is a finding: a retry hides a flaky test), or a `waitForTimeout` in a spec | major | yes |
   | 4 | `webServer` missing, or the jar mode reuses an existing server | major | yes |
   | 5 | ports or a readiness URL written outside `server.ts` | minor | yes |
   | 6 | `@playwright/test` not pinned to an exact version | minor | yes |
   | 7 | `actionTimeout`, `screenshot: "only-on-failure"` or `trace: "retain-on-failure"` missing | minor | yes |
   | 8 | a `-D` flag in `appFlags` without a comment saying why | minor | — |
   | 9 | a spec locating by CSS or XPath where a role, label or text would do | minor | — |
   | 10 | an htmx action whose `waitForResponse` starts after the action instead of in `Promise.all` with it, or an unanchored `/uiroute/` match | minor | yes |
   | 11 | a spec asserting on data another test or a rerun can change, without a unique run ID | minor | — |
   | 12 | `node_modules/`, `test-results/`, `playwright-report/` not git-ignored, or committed | minor | part: not git-ignored; by hand: committed |
   | 13 | the README's `## Architecture` section lacks the link to tta's `docs/techniques/e2e-testing/README.md`, or points elsewhere than the reference render's | minor | part: the link; by hand: elsewhere than the reference render's |
   | 14 | a page of the user's own without a spec | minor | yes |
   | 15 | no `locale: "en-US"` in the config's `use`; or `language.spec.ts` uses a language the project no longer has | minor | — |
   | 16 | `workers` is not 1 while the specs share the five tables, or a test that needs a free table does not start with `freeAllTables`. In a project without that shared resource: clean | major | — |
   | 17 | a flow spec of the reference render is missing (`navigation`, `push-channel`, `error-banner`, `language`, `dev-reload`, with htmx-hono `new-version`) while the project still has what it tests | minor | — |

   A project from tta before 0.18 has other pages and fewer specs. The reference render shows which; judge rows 1 and 15 to 17 by it.
5. **Verify.** Run `./mvnw verify`, then in `e2e-playwright/`: `npm ci`, `npm run install:browsers`, `npm test`. The first `npm test` builds the whole project before the browser starts; with Kafka it starts `quarkus:dev` and needs Docker. After the build, tta's own specs take about a minute. It also checks the fixes from step 4. Done when all exit 0. A red spec is either a page the user changed (adapt the spec) or a real bug the suite found (report it, don't hide it): decide which, and say so.
6. **Report:**
   - the conformance check: the filled-in table from step 4, all 17 rows, as it is;
   - what was added: `e2e-playwright/` and its files (the table above), the specs, the README link;
   - what was adapted: each spec changed for a renamed page or a user rule, each spec left out for a deleted slice, every file where the patch did not apply as is;
   - how to run it: `npm test`, `npm run test:headed`, `E2E_SERVER=dev` or `E2E_SERVER=jar` for the other mode, and `E2E_PORT` (with the UI's second port, if it has one) for other ports;
   - the user's own pages without a spec, and the offer to write one.
