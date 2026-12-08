---
name: htmx-hono
description: Add an htmx 4 + Hono-templates-in-the-browser frontend (the inbound-http-json-vm module) to a Quarkus project made by the tta Scaffolder, by applying the patch from `./ttaw diff --add htmx-hono` to the user's code with judgment. Quarkus answers {route, vm} JSON envelopes; Java view models, route names and mutation URLs are generated into TypeScript so a mismatch breaks mvn verify. Use when the user asks for an htmx or Hono UI, a new page or component route, or an htmx + Hono conformance check in a tta project.
---

# htmx + Hono in the browser

Gives a tta project an HTML UI without server-side rendering, keeping every change the user has made since generating it. Quarkus answers JSON **envelopes** `{route, vm}`. A small htmx 4 extension in the browser runs the Hono `html` template named by `route` on `vm` and hands the HTML to htmx's normal swap. Java is the source of truth: typescript-generator turns the view models, the route and event names, and the mutation URLs into TypeScript, and `tsc --noEmit` runs inside `./mvnw verify`. A renamed field or a misspelled route is a red build, not a blank page.

tta's templates are the only source of the code; this skill fetches them as a patch for exactly this project, applies it, and does the part a patch can't: merging into files the user changed, and reporting what that changed.

Arguments: `$ARGUMENTS`

## The technique

The technique is defined in the tta repo: [docs/techniques/htmx-hono/README.md](https://github.com/svene/2026-12-06_tta/blob/main/docs/techniques/htmx-hono/README.md), on the Technology [docs/technologies/http-json-vm/README.md](https://github.com/svene/2026-12-06_tta/blob/main/docs/technologies/http-json-vm/README.md) (envelopes, Component routes, Actions, UI events). This section is how tta generates it in a Quarkus project.

Everything lives in one module, **`inbound-http-json-vm`** (JSON view models for our own UI; `inbound-http-jsonapi` stays for machine clients). tta's `reservation` slice (and `order`, with Kafka) is the pattern for every page.

**Reads: component routes.** One endpoint, `GET /uiroute/{name}` (`cross.htmlrender.infra.UiRouteReceiver`), answers `UiResponse(route, vm)` for every value of the `UiRouteName` enum. Each feature's `*UiReceiver` implements `UiRouteSource` and maps its routes to view-model builders. A route served twice or not at all fails the boot.

**Writes: action receivers.** Mutations live in a feature's `*ActionReceiver`: a JAX-RS resource with a literal `@Path`, whose methods return `Response` (blocking; `Uni<T>` and `void` are unsupported).
- Success: **204** plus `HX-Trigger: <UiEventName>`. The affected components listen with `hx-trigger="${eventName("…")} from:body"` and re-fetch their route.
- Invalid input: **400** with the form's own envelope, `{route: <FormRoute>, vm: {…submitted values…, errors: {field: message}}}`. One template renders both states, and the form re-renders into the same target. A form VM always carries `errors` (empty on GET); in TS it is refined to `Partial<Record<keyof XxxVM, string>>`. Without the validation Technique, `ReservationActionReceiver` checks the form with a demo `validate()`; with it, through `Reservation.parse()`, the pattern a real feature's form follows.
- Navigation: `HX-Redirect`. Header names are in `HtmxHeaders`.

**View models** are records named `*VM`, next to their Receiver in `feature.<x>`.

**The browser side**, in `cross.htmlrender.infra` (the machinery) and `cross.htmlrender.app` (this app's routes, API clients and enums):

| File | Role |
|---|---|
| `hx-hono.ts` | the esbuild entry and the `hono` extension: sets `Accept: application/json, text/html;q=0.9`, renders envelopes in `htmx_after_request`, never swaps a 5xx (`config.noSwap`) or a problem details response (`application/problem+json`, e.g. a view model's 404 or 405) and shows `#error-banner` instead, with generic text, never the problem's `detail` |
| `routes.ts` | `routes = {…} satisfies Record<UiRouteName, RouteDefinition>` |
| `render.ts` | the only place that calls `String(...)` on a template result |
| `route-types.ts` | `HtmlResult`, `RouteDefinition` |
| `api.ts`, `api-client.ts`, `route-helpers.ts` | `nameUrl`, `nameIdUrl`, `eventName`, and one URL-only client per action receiver: `hx-post="${reservationApi.accept()}"` |
| `generated/types/` | `vm-types.d.ts` and `web-api.ts`, written by typescript-generator in `process-classes`; git-ignored |

Each component's template (`reservation-page.ts`) sits in its `feature.<x>` package, next to its VM. Templates use `hono/html`, no JSX.

**Styling: Bulma 1, vendored** like htmx at a versioned path, `META-INF/resources/css/bulma/1.0.4/bulma.min.css`, and linked from `index.html`. No npm package, no Sass, no CDN. Templates use Bulma's classes (`title`, `box`, `columns`, `field`/`control`/`label`/`input`, `button is-primary`, `help is-danger` for a form error); `#error-banner` is a `notification is-danger`. Bulma 1 follows the OS dark mode; `data-theme="light"` on `<html>` opts out. To upgrade, vendor the new `bulma.min.css` under its own version directory and change the `<link>`.

**Gotchas** (kept as comments in `hx-hono.ts` and `index.html`):
- htmx 4 extensions are global: the hooks run for every request, whatever `hx-ext` says.
- Hooks are synchronous: every template must be in the bundle. Lazy chunks would need a `ctx.fetch` override.
- `index.html` loads the vendored htmx (`js/htmx/<version>/htmx.js`), then the bundle. Neither is `defer`red, because `registerExtension` must run before htmx processes the page.
- The `hx-*` verb is a plain attribute: nothing ties it to the Java method's annotation at compile time. The conformance check and an e2e test catch a mismatch.

**Build.** `frontend-maven-plugin` installs a pinned Node into the module's `node/`, runs `npm ci` (`initialize`), then after codegen `tsc --noEmit` and the esbuild bundle (`process-classes`). The bundle lands in `target/classes/META-INF/resources/js/hono/`, so it ships inside the module jar.

**Dev loop.** `./mvnw quarkus:dev -pl app-server -am`, and in `inbound-http-json-vm`: `npm run watch`. `cross.devreload` (`JsBundleWatcher`, `DevReloadSSE`, dev profile only) reloads the page when the bundle changes.

## Inputs

| Input | Default |
|---|---|
| project directory | the current directory |

**Never commit.** The changes are left for the user to review.

## Steps

1. **Check the precondition.** The project root must have `./ttaw` and `.tta-scaffolder.properties`. If either is missing, stop: the project was not made by the tta Scaffolder (0.6.0 or later). Tell the user to generate a project with tta and move their code into it; other projects are not supported. Nothing is changed. Windows is not supported (`ttaw` is a POSIX shell script).

   Then read `.tta-scaffolder.properties`. With `htmx-hono=true`, the module is there already: to add a page or component, follow [references/add-page.md](references/add-page.md); otherwise run the conformance check ([references/conformance-check.md](references/conformance-check.md)). Otherwise go on.
2. **Get the reference patch.** Ask the user to commit or stash first if the working tree is not clean, so the result can be reviewed as one diff. Then:
   ```sh
   rm -rf target/tta
   mkdir -p target/tta
   ./ttaw diff --add htmx-hono --target target/tta/render > target/tta/htmx-hono.patch
   ```
   `target/tta/` is scratch inside the project: `target/` is git-ignored, and nothing is written outside the project. It starts empty because tta refuses a non-empty directory. Keep it until step 6's report is written (step 4 compares against the reference render in it), then delete it.
   Exit 2 is a usage error (for example, htmx-hono is already present): show the message and stop. Exit 1: show the error and stop. A missing JBang means the user has to install it (<https://www.jbang.dev>). Done when the patch is written. Read it whole before applying it.
3. **Apply it with judgment.**
   - Run `git apply --3way target/tta/htmx-hono.patch`. Files the user never changed apply cleanly; resolve every conflict or rejected hunk by hand so the result has both the user's edits and the Technique's.
   - **Copy vendored and generated files from `target/tta/render`**, never from the patch text: `package-lock.json`, `js/htmx/4.0.2/htmx.js`, `css/bulma/1.0.4/bulma.min.css`. Compare them byte for byte afterwards.
   - Watch the shared files the user may have edited: the parent `pom.xml` (the module), `app-server/pom.xml` (the dependency; keep the user's, such as a health extension), `.gitignore` (`node/`, `node_modules/`, `generated/`), `README.md` (the Architecture link; keep the user's sections).
   - **The start page.** `index.html`'s `<main id="app" hx-get=…>` loads `ReservationPage`. If the user's project serves its own `index.html` or something else at `/`, ask which wins, and report it.
   - **A renamed or deleted slice** the patch builds on (`reservation`, with Kafka `order`): the page's Receivers call that slice's Handler. Apply them against the renamed Handler; for a deleted slice, leave its page out, remove its route and event names from `UiRouteName`, `UiEventName`, `routes.ts` and `api.ts`, pick another start page with the user, and say so.
   - **User rules on the JSON API.** Without the validation Technique, `ReservationActionReceiver` has its own demo `validate()`, a copy of tta's original rules. If the user added a rule to `ReservationReceiver.validate()` (for example at most 20 persons), the form would not enforce it: add the same rule to the form's check, and suggest the validation skill, which puts such rules on the domain value once. With validation present, the form parses through `Reservation.parse()` and already enforces every constraint there.
   - **Test data** in `ReservationUiTest` that clashes with a user rule (for example 42 persons against a maximum of 20): change it to a value valid under the user's rule. Do not weaken the rule.
   - **The user's own slices** get no page from the patch. Offer them afterwards through [references/add-page.md](references/add-page.md).
   - Apply the `.tta-scaffolder.properties` hunk (`htmx-hono=true`), so the recorded Choices stay right.

   Done when no conflict markers or `*.rej` files are left.
4. **Check conformance.** Go through the 17 rows of the checklist below against the changed project, one by one. Check the rows by hand, except in a project from tta 0.7 or later (`scaffolder-version` in `.tta-scaffolder.properties`) that has `HtmxHonoConventionsTest` in `app-server/src/test/java/`, not `@Disabled`: there `./mvnw verify` checks the rows marked in the Build column. Give a `yes` row the verdict `build` (`| <#> | <check, shortened> | build |`); step 5's green build confirms it, and a test that fails there is a finding, fixed like any other. Check the by-hand part of a `part` row and give it `clean` or `finding`. Where a row compares files, compare with the reference render in `target/tta/ref` (render it with `./ttaw target/tta/ref --choices .tta-scaffolder.properties --non-interactive` if it is not there yet). Fix a finding in what this skill added or merged now; leave a finding in the user's own code for the report. The output of this step is the filled-in table: one line per row, `| <#> | <check, shortened> | clean |` (also for a row that does not apply), or `| <#> | <check, shortened> | finding (<severity>): <file:line>, fixed / left for the user |`. Done when the table has all 17 rows, each `clean`, `finding` or `build`, and no major finding is left in what this skill changed.

   | # | Check | Severity | Build (tta ≥ 0.7) |
   |---|---|---|---|
   | 1 | `routes` in `routes.ts` lacks `satisfies Record<UiRouteName, RouteDefinition>` | major | yes |
   | 2 | a hand-written VM type in TS: a `type`/`interface` for a view model outside `generated/types/` | major | part: a type named `*VM`; by hand: a view-model type with another name |
   | 3 | a literal URL in a mutation attribute: an `hx-post`, `hx-put`, `hx-patch` or `hx-delete` value that is not a call on an API client from `api.ts` (`${<x>Api.…()}`) | major | yes |
   | 4 | an `hx-*` verb that differs from the HTTP annotation of the Java method its URL comes from (`hx-post` on a `@PUT` method). Match each mutation attribute to its `*ActionReceiver` method through the client call | major | yes |
   | 5 | a `*ActionReceiver` method returning anything but `Response` (`void`, `Uni<…>`, an entity) | major | yes |
   | 6 | an action that answers success with a body to swap instead of 204 + `HX-Trigger` (or `HX-Redirect`), or invalid input with anything but a 400 form envelope | minor | — |
   | 7 | a literal URL in `hx-get`, or a literal event name in `hx-trigger`, instead of `nameUrl`/`nameIdUrl`/`eventName` | minor | yes |
   | 8 | `String(` on a template result outside `render.ts` | minor | yes |
   | 9 | `hx-hono.ts` no longer sets `Accept` in `htmx_config_request` | major | yes |
   | 10 | 5xx missing from `htmx.config.noSwap`, a problem details response (`application/problem+json`, any status) swapped instead of marking the element failed in `#error-banner`, or no `#error-banner` in `index.html`. htmx 4 swaps a 4xx body and `noSwap` keys on the status only, so `htmx_after_request` sets `ctx.swap = "none"` for `application/problem+json` and returns normally; returning `false` cancels the event, so `htmx:after:request` listeners and `htmx:response:error` don't fire (a finding too). The view models' 404/405/5xx are problem details only because of row 9's `Accept`, so a change to either row affects the other | major | part: `noSwap` and `#error-banner`; by hand: the `ctx.swap` hook |
   | 11 | `index.html` does not link the vendored Bulma (`/css/bulma/<version>/bulma.min.css`), or loads it from a CDN, unless the project deliberately uses another CSS framework | minor | part: a Bulma link that is not the vendored path; by hand: no Bulma and no deliberate other CSS framework |
   | 12 | `index.html` loads the bundle before htmx, or either `<script>` is `defer`red, `async` or a module | major | yes |
   | 13 | a `cross.devreload` bean without `@IfBuildProfile("dev")` | major | yes |
   | 14 | `tsc --noEmit` (the `typecheck` execution) missing from the module pom, or bound to a phase after `verify` | major | yes |
   | 15 | `generated/`, `node/` or `node_modules/` not git-ignored, or committed | minor | part: not git-ignored; by hand: committed |
   | 16 | typescript-generator driven by gmavenplus or another script instead of its two plugin executions: a deviation from the technique, recorded in the report | minor | — |
   | 17 | the README's `## Architecture` section lacks the htmx + Hono link (tta's `docs/techniques/htmx-hono/README.md`), or it was changed from its generated version | minor | part: the link; by hand: changed from its generated version |
5. **Verify.** Run `./mvnw verify`. The first build downloads Node and the npm packages. It also checks the fixes from step 4. Done when the build is green.
6. **Report:**
   - the conformance check: the filled-in table from step 4, all 17 rows, as it is;
   - what was added: the module `inbound-http-json-vm` and its wiring, the reservation page at `/` (and the orders section with Kafka), Bulma and htmx vendored, `ReservationUiTest` (and `OrderUiTest`), `UiRouteReceiverUnitTest`, the `.gitignore` entries and the README link;
   - what was adapted: every file where the patch did not apply as is, each user rule copied into the form, each test value changed;
   - behaviour changes: what `/` now serves, and any rule the user's code now enforces on a new path;
   - the dev loop: `./mvnw quarkus:dev -pl app-server -am`, and in `inbound-http-json-vm` `npm run watch`.

   Mention that the reservation page is the pattern for a real page ([references/add-page.md](references/add-page.md)), and that browser tests come with the playwright skill.
