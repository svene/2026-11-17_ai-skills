---
name: hono-in-front
description: Add an htmx 4 UI rendered on a Hono Front server (the modules inbound-http-json-vm and ui-hono, Node in front of Quarkus) to a Quarkus project made by the tta Scaffolder, by applying the patch from `./ttaw diff --add hono-in-front` to the user's code with judgment. Quarkus answers {route, vm} JSON envelopes; the Front server renders them to HTML and passes everything else on. Use when the user asks for Hono in front of Quarkus, a Front server, server-rendered Hono templates, a new page or component in such a project, its Kubernetes deployment, or a Hono-in-front conformance check in a tta project.
---

# Hono in front

Gives a tta project an HTML UI rendered on a second server, keeping every change the user has made since generating it. The **Front server** `ui-hono`, Hono on Node, takes every browser request. It fetches JSON **envelopes** `{route, vm}` from Quarkus, runs the Hono `html` template named by `route` on `vm`, and answers HTML; everything else it passes to Quarkus. Quarkus renders nothing.

tta's templates are the only source of the code; this skill fetches them as a patch for exactly this project, applies it, and does the part a patch can't: merging into files the user changed, and reporting what that changed.

Arguments: `$ARGUMENTS`

## The technique

The rules and the background are defined in the tta repo: [the Technique](https://github.com/svene/2026-12-06_tta/blob/main/docs/techniques/hono-in-front/README.md), [with Quarkus](https://github.com/svene/2026-12-06_tta/blob/main/docs/technologies/hono-quarkus/README.md) and [ADR 0006](https://github.com/svene/2026-12-06_tta/blob/main/docs/adr/0006-hono-in-front.md). This section is how tta generates it.

**Quarkus's side, `inbound-http-json-vm`**, is that of the [htmx-hono skill](../htmx-hono/SKILL.md): component routes (`*UiReceiver`), Actions (`*ActionReceiver`: 204 + `HX-Trigger`, or problem details), `*VM` records, the templates next to them, the enums `UiPage`, `UiRouteName` and `UiEventName`, and the generated TypeScript. tta's `reservation` slice (pages Restaurant and Tables) and `order` slice (page Kitchen) are the pattern. Three things differ:
- There is no shell, no bundle, no `hx-hono.ts` and no `PageReceiver`. Quarkus serves no page and no asset of the UI.
- Without OpenAPI, an Action has no `@Produces`: the browser's `Accept: text/html` reaches it unchanged, and `@Produces(APPLICATION_JSON)` would make it answer `406`.
- The templates run on the Front server, so they use nothing of the browser (`document`, `window`).

**The Front server, `ui-hono`**, has generic handlers and no code per page or route:

| File | Role |
|---|---|
| `src/server.ts` | the handlers, in this order: `/assets/<version>/*`; `GET /uiroute/:name`; `GET` of each Page URL; `/`, a 302 to the default page; everything else passed through |
| `src/pages.ts` | the Page table, `uiPages satisfies Record<UiPage, PageEntry>`; its first entry is the default page |
| `src/shell.ts` | the full HTML document, with the Menu drawn from the Page table |
| `src/inbound.ts` | the only file that names `inbound-http-json-vm`'s sources; imports them in place |
| `src/language.ts`, `src/catalogs.ts` | the language of each request; the Message catalogs, read at startup |
| `src/main.ts`, `src/dev.ts` | the entries for production and for `npm run dev` |
| `browser/` | the bundle `front.js`: `error-rules.ts`, the `form-problems` and `ui-events` extensions, the language switcher. It renders nothing and holds no texts |
| `static/` | htmx, `hx-sse` and Bulma, vendored |
| `test/server.test.ts` | the Front server against a stub of Quarkus; `./mvnw verify` runs it |

**Pages.** The `UiPage` enum is the Page table. The first constant is the default page, and the Menu lists the constants in their order. Menu links are real links, boosted by `hx-boost:inherited="true"` on the `<nav>`. A Page URL answers the fragment only for `HX-Request: true` with an `HX-Request-Type` other than `full`; everything else, a boosted click and a history restore included, gets the full page.

**Pass-through.** Method, body, status and headers go through unchanged, redirects unfollowed, each `Set-Cookie` on its own. The client's `Forwarded` and `X-Forwarded-*` are dropped and set fresh; only a proxy named in `TRUSTED_PROXIES` is believed. A redirect, `401` or `403` from Quarkus is never rendered as a page: security stays in Quarkus. One answer is changed: problem details get the translated `text`.

**Texts** are translated by the Front server, per request, in the language of the `lang` cookie or `Accept-Language`; answers name both in `Vary`, and a page is `Cache-Control: private`.
- Templates call `t("<slice>.<component>.<element>", params)` from `infra/i18n.ts`, English in `src/main/messages/en.json`, each other language in a file beside it. The functions throw outside a request, so never call them when a module is loaded.
- `infra/i18n.ts` imports nothing from hono: the two modules have a copy of hono each, and the other copy's request context is empty. The Front server hands the language in with `useCatalogs(catalogs, requestLanguage)`; a unit test of a template calls `useCatalogs(catalogs, () => ({language: "en", formatTag: "en"}))` in its setup.
- The browser has no catalog. The shell carries the few texts the bundle shows as `data-` attributes of `#error-banner`.

**Push channel.** As with htmx-hono: the shell opens `GET /ui-events` once, on an element with an `id` and `hx-preserve`; a push is a UI event, and the components that show the changed data re-fetch. The Front server passes the stream on, `X-Accel-Buffering: no` included. In dev mode only, it adds the UI event `DevReload`.

**Deployment**: one pod, two containers, both images from one build (`ui-hono/Dockerfile`, `app-server/src/main/docker/Dockerfile.jvm`, `kubernetes/deployment.yaml`, an example to adapt).
- Quarkus listens on the pod's `localhost` in production (`%prod.quarkus.http.host=127.0.0.1`) and trusts only the Front server as proxy. Its readiness probe goes through the Front server: `/q/health/ready` on port 3000. A probe of port 8080 is refused.
- `%prod.quarkus.http.host-validation.require-localhost=false`. Without it, every host but `localhost` gets a `400` in production; dev mode and tests don't show it.
- The Front server closes on `SIGTERM` and exits after 5 seconds at the latest, so an open push channel does not hold up the pod.
- Behind an Ingress that ends TLS, `TRUSTED_PROXIES` names its address, or the narrowest range that holds it.

**Dev loop**: `./mvnw quarkus:dev -pl app-server -am`, and in `ui-hono` `npm run dev`; then open <http://localhost:3000>. A changed view model, route or page needs `./mvnw process-classes`.

## Inputs

| Input | Default |
|---|---|
| project directory | the current directory |

**Never commit.** The changes are left for the user to review.

## Steps

1. **Check the precondition.** The project root must have `./ttaw` and `.tta-scaffolder.properties`. If either is missing, stop: the project was not made by the tta Scaffolder. Tell the user to generate a project with tta and move their code into it; other projects are not supported. Nothing is changed. Windows is not supported (`ttaw` is a POSIX shell script).

   Then read `.tta-scaffolder.properties`:
   - `ui=hono-in-front` (before tta 2.0: `hono-in-front=true`): it is there already. To add a page or component, follow [references/add-page.md](references/add-page.md); otherwise run the conformance check ([references/conformance-check.md](references/conformance-check.md)).
   - another UI (`htmx-hono`, `hono-behind`, `jablona`): stop and say so; each has a skill of that name. A project has one HTML UI, and tta refuses to add a second.
   - `ui=none`: go on. With `scaffolder-version` before 0.12, that tta has no Hono in front: stop and say so.
2. **Get the reference patch.** Ask the user to commit or stash first if the working tree is not clean, so the result can be reviewed as one diff. Then:
   ```sh
   rm -rf target/tta
   mkdir -p target/tta
   ./ttaw diff --add hono-in-front --target target/tta/render > target/tta/hono-in-front.patch
   ```
   `target/tta/` is scratch inside the project: `target/` is git-ignored, and nothing is written outside the project. It starts empty because tta refuses a non-empty directory. Keep it until step 6's report is written, then delete it.
   Exit 2 is a usage error (for example, a UI is already present): show the message and stop. Exit 1: show the error and stop. A missing JBang means the user has to install it (<https://www.jbang.dev>). Done when the patch is written and you know what it changes: list its files with `git apply --numstat target/tta/hono-in-front.patch`, and read the hunks of the files that exist already. The patch has over 11,000 lines, mostly vendored files; don't read it in full.
3. **Apply it with judgment.**
   - Run `git apply --3way target/tta/hono-in-front.patch`. Files the user never changed apply cleanly; resolve every conflict by hand so the result has both the user's edits and the Technique's.
   - **Copy vendored and generated files from `target/tta/render`**, never from the patch text: both `package-lock.json`, and everything under `ui-hono/static/`. Compare them byte for byte afterwards.
   - Watch the shared files the user may have edited: the parent `pom.xml` (two modules), `app-server/pom.xml`, `application.properties`, `ArchitectureTest` and `QuarkusConventionsTest` (keep the user's rules), `.gitignore`, `README.md` (the Architecture links, the sections on messages and on Kubernetes; keep the user's sections).
   - **`quarkus-smallrye-health` twice.** The patch adds it to `app-server/pom.xml`. If the user has it already, the file now has it twice, also when git reports no conflict there or a conflict shows only one of them. Delete one, then count: `grep -c quarkus-smallrye-health app-server/pom.xml` must print `1`. No build finds it: Maven only warns about a duplicate.
   - **Who calls Quarkus directly today?** From now on the packaged app listens on `127.0.0.1` only. A client of the JSON API, a health probe, a container port or a Compose file that names Quarkus's port has to go to the Front server's port 3000, which passes it on. Look for the user's own Dockerfile, Compose, Kubernetes and CI files and for `quarkus.http.*` settings. Never overwrite a deployment file of the user's with tta's example: adapt theirs to the rules under **Deployment** above, or, where that is a decision of theirs, leave it and report it. A `quarkus.http.port` of their own goes into `UPSTREAM` of the Front server.
   - **The user's own URLs.** The Front server answers `/`, `/restaurant`, `/tables`, `/kitchen`, `/uiroute/…` and `/assets/…`; the Actions take `/reservations` and `/tables/{number}/…`. Everything else of the user's still works, static files included. If their project serves something at one of these, ask which wins, and report it.
   - **A renamed or deleted slice** the patch builds on (`reservation`, `order`): apply the page's Receivers against the renamed Handler. For a deleted slice, leave its page and its `<x>-routes.ts` out, remove its names from `UiPage`, `UiRouteName`, `UiEventName` and `api.ts`, its route table from `routes.ts` and its codes from every file in `src/main/messages/`, remove what embeds its components (the occupied tables load the `order` slice's `TableOrders`), and say so. The first `UiPage` constant left is the default page: pick it with the user. `ui-hono` needs no change.
   - **User rules on the JSON API.** Without the validation Technique, `ReservationActionReceiver` and `OrderActionReceiver` have their own demo `validate()`, copies of tta's original rules. If the user added a rule to `ReservationReceiver.validate()` or `OrderReceiver.validate()` (for example at most 20 persons), the form would not enforce it. Add the same rule to the form's `validate()`, and the matching attribute to the constraints in its `*FormVM` (`"max", "20"`), so the browser blocks it too; the test of the form's Field constraints (`ReservationUiTest`, `OrderUiTest`) compares the whole map and gets the attribute as well. With `openapi=true`, state it in the form's schema in the spec too. Suggest the validation skill, which puts such rules on the domain value once. With validation present nothing needs copying.
   - **Test data** in the new tests that clashes with a user rule (for example 42 persons against a maximum of 20): change it to a value valid under the user's rule. Do not weaken the rule.
   - **The user's own slices** get no page from the patch. Offer them afterwards through [references/add-page.md](references/add-page.md).
   - Apply the `.tta-scaffolder.properties` hunk (`ui=hono-in-front`), so the recorded Choices stay right.

   Done when no conflict markers or `*.rej` files are left.
4. **Check conformance.** Go through the 25 rows of the checklist below against the changed project, one by one. The Build column says what `./mvnw verify` checks, as long as the named test is there, not `@Disabled` and not weakened; a row that names no test is checked by `HonoInFrontConventionsTest` in `app-server`. An older project may lack a test: check its rows by hand there. Give a `yes` row the verdict `build` (`| <#> | <check, shortened> | build |`); step 5's green build confirms it, and a test that fails there is a finding, fixed like any other. Check the by-hand part of a `part` row and give it `clean` or `finding`. Where a row compares files, compare with the reference render in `target/tta/check` (what tta generates with this UI: `./ttaw target/tta/check --choices .tta-scaffolder.properties --non-interactive`; ignore its `.git`). Fix a finding in what this skill added or merged now; leave a finding in the user's own code for the report. The output of this step is the filled-in table: one line per row, `| <#> | <check, shortened> | clean |` (also for a row that does not apply), or `| <#> | <check, shortened> | finding (<severity>): <file:line>, fixed / left for the user |`. Done when the table has all 25 rows, each `clean`, `finding` or `build`, and no major finding is left in what this skill changed.

   A version in brackets is the tta release that first generated the part. In a project whose `scaffolder-version` is older, a missing part is not a finding (`clean`, with "before <version>"), except where the row says otherwise. With `openapi=true`, rows 1 to 6 and 14 read as in [references/openapi.md](references/openapi.md#the-checklist).

   | # | Check | Severity | Build |
   |---|---|---|---|
   | 1 | `pages` in `ui-hono/src/pages.ts` lacks `satisfies Record<UiPage, PageEntry>`, or `routes` in `routes.ts` (in the root package; before tta 2.3 in `cross.htmlrender.app`) lacks `satisfies Record<UiRouteName, RouteDefinition>` | major | yes |
   | 2 | a hand-written TypeScript type for a view model, in either module | major | part: a type named `*VM`; by hand: a view-model type with another name |
   | 3 | a literal URL in `hx-post`, `hx-put`, `hx-patch` or `hx-delete` instead of a call on an API client from `api.ts` | major | yes |
   | 4 | an `hx-*` verb that differs from the HTTP annotation of the Java method its URL comes from | major | yes |
   | 5 | an `*ActionReceiver` method that returns anything but `Response`, or has `@Produces(APPLICATION_JSON)`, on the method or the class: htmx's `Accept: text/html` gets a `406` | major | part: the return type; by hand: `@Produces`. No test sends the browser's `Accept` |
   | 6 | a literal URL in `hx-get`, or a literal event name in `hx-trigger`, instead of `nameUrl`/`nameIdUrl`/`eventName` | minor | yes |
   | 7 | an Action that answers success with a body to swap instead of 204 + `HX-Trigger` (or `HX-Redirect`); or an error that is not problem details from `ProblemResponse` | minor | part: the errors (`ArchitectureTest.json_vm_answers_errors_through_problem_response`); by hand: the success answer |
   | 8 | the Front server knows a page or a route: a Page URL or route name written in `ui-hono`, a handler for one page or one URL of the app in `server.ts`, or business logic, a login or an access rule there | major | part: a literal name; by hand: handlers and logic |
   | 9 | `raw()` on data that may come from a view model, or `String(` on a template result outside `render.ts` and `shell.ts` | major | yes |
   | 10 | page or fragment: a fragment for anything but `HX-Request: true` with an `HX-Request-Type` other than `full`; `Vary` without `HX-Request, HX-Request-Type` or (since 1.14) `Cookie, Accept-Language`; a page that is not `Cache-Control: private` (since 1.14) | major | yes (`server.test.ts`) |
   | 11 | a redirect, `401` or `403` from Quarkus rendered as a page or fragment; a render error that shows a stack trace or answers `200` | major | yes (`server.test.ts`) |
   | 12 | the pass-through: a header, status, cookie or body changed beyond the hop-by-hop headers and the `text` in problem details; redirects followed; the client's `Forwarded` or `X-Forwarded-*` passed on; `X-Forwarded-For` or `-Proto` believed from anyone but `TRUSTED_PROXIES` (since 1.8), `X-Forwarded-Host` from anyone | major | part: `server.test.ts`; by hand: `src/server.ts` against the reference |
   | 13 | Quarkus as the backend: `application.properties` without `proxy-address-forwarding`, `enable-forwarded-host` or `trusted-proxies`, or trusting more than the Front server; without `%prod.quarkus.http.host=127.0.0.1`; without `%prod.quarkus.http.host-validation.require-localhost=false` or an `allowed-hosts` list that has `localhost` (since 1.6; before, its absence is a finding too: every real host name gets a `400` in production) | major | part: the first three are set; by hand: the value of `trusted-proxies`, and the two `%prod` settings |
   | 14 | a page outside the Page table: a Menu entry or a link written into `shell.ts`; `/` going anywhere but to the first entry; a component route's URL pushed (`hx-push-url`) or used in `HX-Redirect`; a link that `hx-get`s a page instead of `<a href="<Page URL>">`; the `<nav>` with plain `hx-boost="true"`, which boosts nothing in htmx 4 (none at all is the project's choice: clean) | major | part: pushed URLs, the redirect and the Menu's boost (`server.test.ts`); by hand: the rest |
   | 15 | Quarkus serves a page or an asset of the UI; an asset outside `/assets/<version>/` or without `immutable`; Bulma, htmx or a font from a CDN, unless the project deliberately uses another CSS framework | minor | part: Quarkus, Bulma and the cache header (`server.test.ts`); by hand: the rest |
   | 16 | the shell's scripts: htmx, `hx-sse.js`, then the bundle, none `defer`red, `async` or a module; an inline script in the `<body>`, which a boosted swap runs again | major | part: order and attributes; by hand: inline scripts |
   | 17 | the browser's error rules: a `4xx` or `5xx` swapped or pushed; a `401` that does not load the page anew; a `403` without the banner; `return false` from a hook; a form without `hx-swap="none"` or `[data-form-problems]`, or with `hx-status` | major | part: `noSwap`, the push and the forms; by hand: `browser/error-rules.ts` against the reference |
   | 18 | the browser bundle renders or translates: a template, `render`, `routes`, `infra/i18n.ts` or a Message catalog imported in `ui-hono/browser/` | major | — |
   | 19 | a component that re-fetches on a UI event `from:body` without `hx-sync="this:queue last"`, or that lists `ChannelOpened` and swaps with `outerHTML`; one that shows changed data but does not list `ChannelOpened`; a form's wrapper that lists `ChannelOpened` or its event `from:body`; an Action that sends `HX-Trigger` without broadcasting the event (since 1.2) | minor | part: `queue last` and `outerHTML`; by hand: the rest |
   | 20 | the push channel: not opened exactly once in the shell with an `id` and `hx-preserve`; `hx-ui-events.ts` without `ctx.request.cache = "no-store"` (in Firefox only one tab gets a channel) or without the retry of the first connect; `UiEventsSSE` without `X-Accel-Buffering: no`, or the Front server not passing it on; `DevReload` sent in production. tta generates the retry since 1.3, the header since 1.7 and `no-store` since 2.0: in a project from 1.2 on, their absence is a finding although an older reference render lacks them too. With a login, also a `401` that is retried ([When the first connect fails](https://github.com/svene/2026-12-06_tta/blob/main/docs/techniques/server-push/htmx.md#when-the-first-connect-fails)) | major | part: the element, the header passed on and `DevReload` (`server.test.ts`); by hand: `hx-ui-events.ts` and `UiEventsSSE` |
   | 21 | text outside the Message catalog: a literal text in a template, `shell.ts` or `server.ts`, an English default beside a code, a sentence composed in a view model, a code built from parts; a code of `en.json` missing in another language file (since 1.14) | minor | part: `tsc` for unknown codes, and a build warning for missing translations; by hand: the rest |
   | 22 | where the language comes from: `infra/i18n.ts` importing from hono, `t` or a format called when a module is loaded, `t` with a fallback instead of the error outside a request, a text of the bundle that does not come from `#error-banner` (since 1.14) | major | part: the errors of `t` (`ui-hono/test/i18n.test.ts`); by hand: the imports and the bundle |
   | 23 | the build: `typecheck` missing in either module or bound after `verify`; `ui-hono`'s `test` execution missing, or `server.test.ts` weakened against the reference; `hono` in different versions in the two `package.json`; the Node version of `ui-hono/Dockerfile` differing from `ui-hono/pom.xml`; build output (`node/`, `node_modules/`, `dist/`, `generated/`) not git-ignored, or committed | major | part: `typecheck` and `.gitignore`; by hand: the rest |
   | 24 | the deployment, in `kubernetes/` or the user's own files (since 1.6): Quarkus's readiness probe on its own port instead of `/q/health/ready` through the Front server's; no `quarkus-smallrye-health`; Quarkus's port in a Service; the two containers in different pods or versions; `main.ts` without the `SIGTERM` handler or its 5-second limit; `TRUSTED_PROXIES` with a range wider than the Ingress's | major | — |
   | 25 | the README's `## Architecture` section lacks the links to Hono in front and Hono in front of Quarkus, or they were changed from the generated version | minor | part: the links; by hand: changed from the generated version |
5. **Verify.** Run `./mvnw verify`. The first build downloads Node and the npm packages. It also checks the fixes from step 4. Done when the build is green. If the project has `e2e-playwright/`, run `npm test` there too.
6. **Report:**
   - the conformance check: the filled-in table from step 4, all 25 rows, as it is;
   - what was added: the modules `inbound-http-json-vm` and `ui-hono`, the pages Restaurant, Tables and Kitchen with the Menu, the push channel, the texts in English and German, the health extension, the Dockerfiles and the Kubernetes example, the tests, the `.gitignore` entries and the README sections;
   - what was adapted: every file where the patch did not apply as is, each user rule copied into the form, each test value changed;
   - behaviour changes: the packaged Quarkus is reachable on `localhost` only, so **every client goes through the Front server on port 3000**, and running the jar alone shows no page; what `/` and the Page URLs now serve; `/q/health` is reachable from outside unless an Ingress leaves `/q` out; any rule the user's code now enforces on a new path;
   - the user's deployment files that still name Quarkus's port;
   - how to run it: the dev loop above; packaged, `java -jar app-server/target/quarkus-app/quarkus-run.jar` and `node ui-hono/dist/server.mjs`.

   Mention that the `reservation` slice is the pattern for a real page ([references/add-page.md](references/add-page.md)), and that browser tests come with the playwright skill.
