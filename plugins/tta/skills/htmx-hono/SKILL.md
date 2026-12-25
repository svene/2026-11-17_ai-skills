---
name: htmx-hono
description: Add an htmx 4 + Hono-templates-in-the-browser frontend (the inbound-http-json-vm module) to a Quarkus project made by the tta Scaffolder, by applying the patch from `./ttaw diff --add htmx-hono` to the user's code with judgment. Quarkus answers {route, vm} JSON envelopes and every Page URL with one shell; Java view models, pages, route names and mutation URLs are generated into TypeScript so a mismatch breaks mvn verify. Use when the user asks for an htmx or Hono UI, a new page or component route, or an htmx + Hono conformance check in a tta project.
---

# htmx + Hono in the browser

Gives a tta project an HTML UI without server-side rendering, keeping every change the user has made since generating it. Quarkus answers JSON **envelopes** `{route, vm}`. A small htmx 4 extension in the browser runs the Hono `html` template named by `route` on `vm` and hands the HTML to htmx's normal swap. Java is the source of truth: typescript-generator turns the view models, the page, route and event names, and the mutation URLs into TypeScript, and `tsc --noEmit` runs inside `./mvnw verify`. A renamed field or a misspelled route is a red build, not a blank page.

tta's templates are the only source of the code; this skill fetches them as a patch for exactly this project, applies it, and does the part a patch can't: merging into files the user changed, and reporting what that changed.

Arguments: `$ARGUMENTS`

## The technique

The technique is defined in the tta repo: [docs/techniques/htmx-hono/README.md](https://github.com/svene/2026-12-06_tta/blob/main/docs/techniques/htmx-hono/README.md), on the Technology [docs/technologies/http-json-vm/README.md](https://github.com/svene/2026-12-06_tta/blob/main/docs/technologies/http-json-vm/README.md) (envelopes, Component routes, Actions, UI events). This section is how tta generates it in a Quarkus project.

Everything lives in one module, **`inbound-http-json-vm`** (JSON view models for our own UI; `inbound-http-jsonapi` stays for machine clients). tta's `reservation` slice (pages Restaurant and Tables) and `order` slice (page Kitchen) are the pattern for every page. `cross.table` in `core` holds the tables both use.

This section describes a project without OpenAPI. With `openapi=true` the spec replaces Java as the source of the names and types: read [references/openapi.md](references/openapi.md) too.

**Reads: component routes.** One endpoint, `GET /uiroute/{name}` (`cross.htmlrender.infra.UiRouteReceiver`), answers `UiResponse(route, vm)` for every value of the `UiRouteName` enum. Each feature's `*UiReceiver` implements `UiRouteSource` and maps its routes to view-model builders. A route served twice or not at all fails the boot.

**Writes: action receivers.** Mutations live in a feature's `*ActionReceiver`: a `@RunOnVirtualThread` JAX-RS resource with a literal `@Path`, whose methods return `Response` (`Uni<T>` and `void` are unsupported).
- Success: **204** plus `HX-Trigger: <UiEventName>` for the page that acted, and the same event through `UiEventsSSE.broadcast` for every other open page.
- Invalid input: **400** problem details from `ProblemResponse.invalidInput(LOG, "<OP>_FORM_INVALID", violations)`, as in the JSON API. A Business rule: **409** from `ProblemResponse.of` with a constant of `cross.problem.ActionProblem`. Never an envelope: nothing is swapped, the input stays as typed, and the `form-problems` extension shows each violation at its field ([ADR 0005](https://github.com/svene/2026-12-06_tta/blob/main/docs/adr/0005-form-errors-are-problem-details.md)). Without the validation Technique, `ReservationActionReceiver` checks the form with a demo `validate()`; with it, through `Reservation.parse()`.
- Navigation: `HX-Redirect` to a Page URL, never to a component route. Header names are in `HtmxHeaders`.

**View models** are records named `*VM`, next to their Receiver in `feature.<x>`. They carry data (ids, numbers, a status, ISO instants), never composed text. A form's VM carries only its Field constraints, `constraints`, input attributes per field; with validation also `messages`, the Message code and parameters for each validity state of the browser.

**Pages.** The `UiPage` enum is the Page table: each constant has a Page URL (`/tables`), a title (a Message code) and its component routes. It is generated into TypeScript (`pages.ts`). `PageReceiver` answers every Page URL with the same static shell; the `page-table` extension fills `<main id="app">` and the Menu from the table. The first constant is the default page, to which `/` redirects (302). The Menu's links are boosted (`hx-boost:inherited="true"`). A link to a page is `<a href="<Page URL>">`. A component route's URL is never pushed into the history ([Pages and navigation](https://github.com/svene/2026-12-06_tta/blob/main/docs/techniques/htmx-hono/README.md#pages-and-navigation)).

**Push channel.** Every page opens `GET /ui-events` (`UiEventsSSE`) once, in the shell, on an element with an `id` and `hx-preserve`. A push is a signal, a UI event with an optional id, never content; `hx-ui-events` fires it on `body` ([Server push with htmx](https://github.com/svene/2026-12-06_tta/blob/main/docs/techniques/server-push/htmx.md)).
- A component that shows changed data lists its events and `ChannelOpened` (the catch-up after every opening) as `from:body`, with `hx-sync="this:queue last"` and `hx-swap="outerMorph"`. With `outerHTML` a waiting re-fetch is lost.
- The wrapper of a form is the exception: it lists only the event of its own Action, without `from:body`, and no `ChannelOpened`, with `hx-swap="outerHTML"`. Anything else would wipe what the user is typing.
- A form or a self-loading part inside a re-fetching component sits in a block with `hx-morph-skip-children` and an `id` that names the record it belongs to.
- A result that comes later is pending state on the server: the pending row polls (`every 2s`) and lists the event with its id (`ReservationConfirmed[detail.id=='…'] from:body`); the finished one has no `every`.

**Texts.** No text in a template, a view model or the shell: templates call `t("<slice>.<component>.<element>", params)` from `infra/i18n.ts`, and `formatNumber`/`formatDate` for a bare value. English is in `src/main/messages/en.json`, each other language in a file beside it. The build generates `message-codes.ts`, so an unknown code breaks `mvn verify`. Codes the server sends (violations, a Business rule's problem type) are translated in the browser too, through `translate`; `form-problems` only shows the ready text ([i18n](https://github.com/svene/2026-12-06_tta/blob/main/docs/techniques/i18n/README.md)).

**The browser side**, in `cross.htmlrender.infra` (the machinery) and `cross.htmlrender.app` (this app's pages, API clients and enums). `main.ts` and `routes.ts` lie in the root package, outside the slices, because they join all features; no slice imports them (before tta 2.3 both are in `cross.htmlrender.app`):

| File | Role |
|---|---|
| `main.ts` | the esbuild entry: registers the four extensions `hono`, `form-problems`, `ui-events`, `page-table` |
| `hx-hono.ts` | the `hono` extension: sets `Accept`, renders envelopes in `htmx_after_request`, reloads the page on another Bundle version. It never swaps a 5xx (`config.noSwap`) or problem details (`application/problem+json`): `#error-banner` shows a generic text, never the problem's `detail`; a form's problem details it translates and leaves to `form-problems` |
| `form-problems.ts` | shows a form's problem details at its fields, the rest in `[data-form-problems]` |
| `hx-ui-events.ts` | the push channel's messages as UI events, `ChannelOpened`, the retry of the first connect, dev reload |
| `page-table.ts`, `pages.ts` | the Menu, the page of the URL and its title; `pages = uiPages satisfies Record<UiPage, PageEntry>` |
| `routes.ts` | joins the slices' route tables: `routes = {...reservationRoutes, ...orderRoutes} satisfies Record<UiRouteName, RouteDefinition>` |
| `feature/<x>/<x>-routes.ts` | the slice's route table, `<x>Routes`: the URL and the template of each of its routes (since 2.3) |
| `render.ts` | the only place that calls `String(...)` on a template result |
| `attrs.ts` | `attrs(constraints, messages?)`, which spreads Field constraints onto an input |
| `i18n.ts` | `t`, `translate`, `formatNumber`, `formatDate`, the user's language and its Message catalog |
| `api.ts`, `api-client.ts`, `route-helpers.ts` | `nameUrl`, `nameIdUrl`, `eventName`, and one URL-only client per action receiver: `hx-post="${reservationApi.request()}"` |
| `generated/types/` | `vm-types.d.ts`, `web-api.ts`, `ui-pages.ts`, `message-codes.ts`, written in `process-classes`; git-ignored |

Each component's template (`restaurant-page.ts`) sits in its `feature.<x>` package, next to its VM. Templates use `hono/html`, no JSX.

**The shell** is `src/main/shell/index.html`, outside the resources. It holds no text, an empty Menu and an empty `<main id="app">`. The build writes the served copy to `target/classes/shell/index.html`.

**Styling: Bulma 1, vendored** like htmx at a versioned path, `META-INF/resources/css/bulma/1.0.4/bulma.min.css`, and linked from the shell. No npm package, no Sass, no CDN. Templates use Bulma's classes (`title`, `box`, `columns`, `field`/`control`/`label`/`input`, `button is-primary`, `help is-danger` for `[data-form-problems]`); `#error-banner` is a `notification is-danger`. Bulma 1 follows the OS dark mode; `data-theme="light"` on `<html>` opts out. To upgrade, vendor the new `bulma.min.css` under its own version directory and change the `<link>`.

**Gotchas** (kept as comments in `hx-hono.ts` and the shell):
- htmx 4 extensions are global: the hooks run for every request, whatever `hx-ext` says.
- Hooks are synchronous: every template must be in the bundle.
- The shell loads the vendored htmx (`js/htmx/<version>/htmx.js`), its `ext/hx-sse.js`, then the bundle. None is `defer`red, because `registerExtension` must run before htmx processes the page.
- An `hx-status:4xx` attribute would override the extension's stop of the swap: forms never have one.
- The `hx-*` verb is a plain attribute that `tsc` does not compare with the Java annotation; `HtmxHonoConventionsTest` does.

**Build.** `frontend-maven-plugin` installs a pinned Node into the module's `node/`, runs `npm ci` (`initialize`), then after codegen `tsc --noEmit` and `bundle.mjs` (`process-classes`). `bundle.mjs` writes `js/hono/hx-hono-<hash>.js` and that name into the shell; the shell's source keeps naming `/js/hono/hx-hono.js`.

**Version skew.** The hash is the Bundle version. `BundleCaching` serves the bundle as immutable, `BundleVersionFilter` puts the header `TTA-Bundle` on every answer to htmx, and `hx-hono.ts` compares it in `htmx_before_response`: a page left open across a deploy reloads instead of rendering a new view model with an old template ([Version skew](https://github.com/svene/2026-12-06_tta/blob/main/docs/techniques/htmx-hono/quarkus.md#version-skew)).

**Dev loop.** `./mvnw quarkus:dev -pl app-server -am`, and in `inbound-http-json-vm`: `npm run watch`. `cross.devreload.JsBundleWatcher` (dev profile only) watches the built shell (`dev-reload.shell`) and broadcasts the UI event `DevReload` on the push channel; the page reloads.

## Inputs

| Input | Default |
|---|---|
| project directory | the current directory |

**Never commit.** The changes are left for the user to review.

## Steps

1. **Check the precondition.** The project root must have `./ttaw` and `.tta-scaffolder.properties`. If either is missing, stop: the project was not made by the tta Scaffolder (0.6.0 or later). Tell the user to generate a project with tta and move their code into it; other projects are not supported. Nothing is changed. Windows is not supported (`ttaw` is a POSIX shell script).

   Then read `.tta-scaffolder.properties`. With `ui=htmx-hono` (before tta 2.0: `htmx-hono=true`), the module is there already: to add a page or component, follow [references/add-page.md](references/add-page.md); otherwise run the conformance check ([references/conformance-check.md](references/conformance-check.md)). With another UI (`hono-in-front`, `hono-behind`, `jablona`), use the skill of that name: a project has one HTML UI, and tta refuses to add a second. With `ui=none`, go on.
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
   - **Copy vendored and generated files from `target/tta/render`**, never from the patch text: `package-lock.json`, `js/htmx/4.0.2/htmx.js`, `js/htmx/4.0.2/ext/hx-sse.js`, `css/bulma/1.0.4/bulma.min.css`. Compare them byte for byte afterwards.
   - Watch the shared files the user may have edited: the parent `pom.xml` (the module), `app-server/pom.xml` (the dependency; keep the user's, such as a health extension), `application.properties` (`ui-events.heartbeat`), `ArchitectureTest` (the rule `json_vm_answers_errors_through_problem_response`; keep the user's rules), `.gitignore` (`node/`, `node_modules/`, `generated/`), `README.md` (the Architecture links and the section on messages and languages; keep the user's sections).
   - **The user's own URLs.** `/` now redirects to `/restaurant`, and the pages take `/restaurant`, `/tables` and `/kitchen`, the Actions `/reservations` and `/tables/{number}/…`. If the user's project serves something at one of them (an `index.html` of its own at `/`, say), ask which wins, and report it.
   - **A renamed or deleted slice** the patch builds on (`reservation`, `order`): the page's Receivers call that slice's Handler. Apply them against the renamed Handler; for a deleted slice, leave its page and its `<x>-routes.ts` out, remove its names from `UiPage`, `UiRouteName`, `UiEventName` and `api.ts`, its route table from `routes.ts` and its codes from every file in `src/main/messages/`, remove what embeds its components (the occupied tables load the `order` slice's `TableOrders`), and say so. The first `UiPage` constant left is the default page: pick it with the user.
   - **User rules on the JSON API.** Without the validation Technique, `ReservationActionReceiver` has its own demo `validate()`, a copy of tta's original rules. If the user added a rule to `ReservationReceiver.validate()` (for example at most 20 persons), the form would not enforce it. Add the same rule to the form's `validate()`, and the matching attribute to the constraints in `ReservationFormVM` (`"max", "20"`), so the browser blocks it too; `ReservationUiTest.formRouteAnswersTheFieldConstraints` compares the whole map and gets the attribute as well. With `openapi=true`, state it in the form's schema in the spec too (`maximum: 20`). Suggest the validation skill, which puts such rules on the domain value once. With validation present, the form parses through `Reservation.parse()`, its constraints and codes are read from `Reservation`, and nothing needs copying.
   - **Test data** in `ReservationUiTest` that clashes with a user rule (for example 42 persons against a maximum of 20): change it to a value valid under the user's rule. Do not weaken the rule.
   - **The user's own slices** get no page from the patch. Offer them afterwards through [references/add-page.md](references/add-page.md).
   - Apply the `.tta-scaffolder.properties` hunk (`ui=htmx-hono`), so the recorded Choices stay right.

   Done when no conflict markers or `*.rej` files are left.
4. **Check conformance.** Go through the 22 rows of the checklist below against the changed project, one by one. Check the rows by hand, except in a project from tta 0.7 or later (`scaffolder-version` in `.tta-scaffolder.properties`) that has `HtmxHonoConventionsTest` in `app-server/src/test/java/`, not `@Disabled`: there `./mvnw verify` checks the rows marked in the Build column. Where the column names a test, the row is checked by the build only if the project has that test; older projects may not, so check it by hand there. Give a `yes` row the verdict `build` (`| <#> | <check, shortened> | build |`); step 5's green build confirms it, and a test that fails there is a finding, fixed like any other. Check the by-hand part of a `part` row and give it `clean` or `finding`. Where a row compares files, compare with the reference render in `target/tta/ref` (render it with `./ttaw target/tta/ref --choices .tta-scaffolder.properties --non-interactive` if it is not there yet). Fix a finding in what this skill added or merged now; leave a finding in the user's own code for the report. The output of this step is the filled-in table: one line per row, `| <#> | <check, shortened> | clean |` (also for a row that does not apply), or `| <#> | <check, shortened> | finding (<severity>): <file:line>, fixed / left for the user |`. Done when the table has all 22 rows, each `clean`, `finding` or `build`, and no major finding is left in what this skill changed.

   With `openapi=true`, rows 1, 2, 3, 4, 5, 7, 16 and 18 read as in [references/openapi.md](references/openapi.md#the-checklist). Rows 18 to 22 are about parts tta has generated since the version in brackets; in a project whose `scaffolder-version` is older, a missing part is not a finding (`clean`, with "before <version>"), except in row 20, which says what to flag there.

   | # | Check | Severity | Build (tta ≥ 0.7) |
   |---|---|---|---|
   | 1 | `routes` in `routes.ts` (in the root package; before tta 2.3 in `cross.htmlrender.app`) lacks `satisfies Record<UiRouteName, RouteDefinition>` | major | yes |
   | 2 | a hand-written VM type in TS: a `type`/`interface` for a view model outside `generated/types/` | major | part: a type named `*VM`; by hand: a view-model type with another name |
   | 3 | a literal URL in a mutation attribute: an `hx-post`, `hx-put`, `hx-patch` or `hx-delete` value that is not a call on an API client from `api.ts` (`${<x>Api.…()}`) | major | yes |
   | 4 | an `hx-*` verb that differs from the HTTP annotation of the Java method its URL comes from (`hx-post` on a `@PUT` method). Match each mutation attribute to its `*ActionReceiver` method through the client call | major | yes |
   | 5 | a `*ActionReceiver` method returning anything but `Response` (`void`, `Uni<…>`, an entity) | major | yes |
   | 6 | an action that answers success with a body to swap instead of 204 + `HX-Trigger` (or `HX-Redirect`); or an error that is not problem details from `ProblemResponse` (400 for invalid input, 409 for a Business rule), such as a 400 form envelope. In a project from tta before 0.10.1, the 400 form envelope is what tta generated: clean | minor | part: the errors (`ArchitectureTest.json_vm_answers_errors_through_problem_response`); by hand: the success answer |
   | 7 | a literal URL in `hx-get`, or a literal event name in `hx-trigger`, instead of `nameUrl`/`nameIdUrl`/`eventName` | minor | yes |
   | 8 | `String(` on a template result outside `render.ts` | minor | yes |
   | 9 | `hx-hono.ts` no longer sets `Accept` in `htmx_config_request` | major | yes |
   | 10 | 5xx missing from `htmx.config.noSwap`; a problem details response (`application/problem+json`, any status) swapped instead of marking the element failed in `#error-banner`; or no `#error-banner` in the shell. htmx 4 swaps a 4xx body and `noSwap` keys on the status only, so `htmx_after_request` sets `ctx.swap = "none"` for `application/problem+json` and returns normally; returning `false` cancels the event, so the other extensions' hooks, `htmx:after:request` listeners and `htmx:response:error` don't fire (a finding too). When the request came from a form, the hook must not mark it failed: it adds the translated `text` and leaves the problem details to the `form-problems` extension, which only shows ready text. Forms have `hx-swap="none"`, a `[data-form-problems]` element and no `hx-status`. The view models' 404/405/5xx are problem details only because of row 9's `Accept`, so a change to either row affects the other | major | part: `noSwap`, `#error-banner` and the forms (`forms_leave_problem_details_to_the_form_problems_extension`); by hand: the `ctx.swap` hook and its form branch |
   | 11 | the shell (`src/main/shell/index.html`; before tta 1.5 `index.html` in the resources) does not link the vendored Bulma (`/css/bulma/<version>/bulma.min.css`), or loads it from a CDN, unless the project deliberately uses another CSS framework | minor | part: a Bulma link that is not the vendored path; by hand: no Bulma and no deliberate other CSS framework |
   | 12 | the shell loads the bundle before htmx, or either `<script>` is `defer`red, `async` or a module | major | yes |
   | 13 | a `cross.devreload` bean without `@IfBuildProfile("dev")` | major | yes |
   | 14 | `tsc --noEmit` (the `typecheck` execution) missing from the module pom, or bound to a phase after `verify` | major | yes |
   | 15 | `generated/`, `node/` or `node_modules/` not git-ignored, or committed | minor | part: not git-ignored; by hand: committed |
   | 16 | typescript-generator driven by gmavenplus or another script instead of its two plugin executions: a deviation from the technique, recorded in the report | minor | — |
   | 17 | the README's `## Architecture` section lacks the htmx + Hono link (tta's `docs/techniques/htmx-hono/README.md`), or it was changed from its generated version | minor | part: the link; by hand: changed from its generated version |
   | 18 | a page outside the Page table: a static `pages/<x>.html`, a Menu entry or a page's content written into the shell, `pages.ts` without its `satisfies`; a component route's URL pushed into the history (`hx-push-url`) or used as the target of `HX-Redirect`; a link to a page that `hx-get`s its component route into `#app` instead of `<a href="<Page URL>">` (since 1.4) | major | part: the table, the Menu and pushed URLs (`pages_and_menu_come_from_the_page_table`, `component_urls_are_never_pushed`); by hand: `HX-Redirect` and links |
   | 19 | a component that re-fetches on a UI event `from:body` without `hx-sync="this:queue last"`, or that lists `ChannelOpened` and swaps with `outerHTML`; one that shows changed data but does not list `ChannelOpened`; a form's wrapper that lists `ChannelOpened` or its event `from:body`; an Action that sends `HX-Trigger` without broadcasting the event (since 1.2) | minor | part: `queue last` and `outerHTML` (`refetches_on_ui_events_queue_the_last_fetch`, `components_that_catch_up_morph_their_swap`); by hand: the rest |
   | 20 | the push channel: not opened exactly once in the shell with an `id` and `hx-preserve`, or through a plain `EventSource`; `hx-ui-events.ts` without `ctx.request.cache = "no-store"`, so in Firefox only one tab gets a channel, or without the retry of the first connect; `UiEventsSSE` without `X-Accel-Buffering: no`. tta generates the retry since 1.3, the header since 1.7 and `no-store` since 2.0: in a project from 1.2 on, their absence is a finding although an older reference render lacks them too (since 1.2; an older project's plain `EventSource` has neither problem). With a login, also a `401` that is retried ([When the first connect fails](https://github.com/svene/2026-12-06_tta/blob/main/docs/techniques/server-push/htmx.md#when-the-first-connect-fails)) | major | part: the element in the shell (`page_opens_the_push_channel_once`); by hand: the rest |
   | 21 | text outside the Message catalog: a literal text in a template or the shell, an English default beside a code, a sentence composed in a view model, a code built from parts; a code of `en.json` missing in another language file (since 1.14) | minor | part: the shell (`shell_holds_no_text`), and `tsc` for unknown codes; by hand: templates, view models, translations |
   | 22 | version skew: the bundle served without a hash in its name, `BundleVersionFilter` or `BundleCaching` gone or limited to some answers, or `hx-hono.ts` no longer comparing `TTA-Bundle` in `htmx_before_response` (since 1.5) | major | part: the server's side (`ShellUnitTest`, `BundleTest`, `BundleVersionTest`); by hand: the comparison |
5. **Verify.** Run `./mvnw verify`. The first build downloads Node and the npm packages. It also checks the fixes from step 4. Done when the build is green.
6. **Report:**
   - the conformance check: the filled-in table from step 4, all 22 rows, as it is;
   - what was added: the module `inbound-http-json-vm` and its wiring, the pages Restaurant, Tables and Kitchen with the Menu, the push channel, the texts in English and German, Bulma and htmx vendored, the tests in `app-server` (`ReservationUiTest`, `ReservationPushTest`, `OrderUiTest`, `PagesTest`, `UiEventsSSETest`, `BundleTest`, `BundleVersionTest`, `HtmxHonoConventionsTest`) and in the module, the `.gitignore` entries and the README links;
   - what was adapted: every file where the patch did not apply as is, each user rule copied into the form, each test value changed;
   - behaviour changes: what `/` and the Page URLs now serve, and any rule the user's code now enforces on a new path;
   - the dev loop: `./mvnw quarkus:dev -pl app-server -am`, and in `inbound-http-json-vm` `npm run watch`.

   Mention that the `reservation` slice is the pattern for a real page ([references/add-page.md](references/add-page.md)), and that browser tests come with the playwright skill.
