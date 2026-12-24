---
name: hono-behind
description: Add an htmx 4 UI rendered on a Hono Render server behind Quarkus (the modules inbound-http-json-vm and ui-hono, Node called by Quarkus) to a Quarkus project made by the tta Scaffolder, by applying the patch from `./ttaw diff --add hono-behind` to the user's code with judgment. Quarkus is the public server; the same URL answers a {route, vm} JSON envelope, or, to a browser, the HTML the Render server makes of it. Use when the user asks for Hono behind Quarkus, a Render server, a new page or component in such a project, its Kubernetes deployment, or a Hono-behind conformance check in a tta project.
---

# Hono behind

Gives a tta project an HTML UI rendered on a second server that only Quarkus talks to, keeping every change the user has made since generating it. The Receivers answer JSON **envelopes** `{route, vm}`. For a caller that asks for `text/html`, a filter pair in Quarkus sends the envelope to the **Render server** `ui-hono`, Hono on Node, which runs the Hono `html` template named by `route` on `vm` and returns HTML.

tta's templates are the only source of the code; this skill fetches them as a patch for exactly this project, applies it, and does the part a patch can't: merging into files the user changed, and reporting what that changed.

Arguments: `$ARGUMENTS`

## The technique

The rules and the background are defined in the tta repo: [the Technique](https://github.com/svene/2026-12-06_tta/blob/main/docs/techniques/hono-behind/README.md), [with Quarkus](https://github.com/svene/2026-12-06_tta/blob/main/docs/techniques/hono-behind/quarkus.md) and [ADR 0012](https://github.com/svene/2026-12-06_tta/blob/main/docs/adr/0012-hono-behind.md). This section is how tta generates it.

**`inbound-http-json-vm`** holds the Receivers, view models and templates, as in the [htmx-hono skill](../htmx-hono/SKILL.md): component routes (`*UiReceiver`), Actions (`*ActionReceiver`: 204 + `HX-Trigger`, or problem details), `*VM` records, the templates next to them, the enums `UiPage`, `UiRouteName` and `UiEventName`, and the generated TypeScript. tta's `reservation` slice (pages Restaurant and Tables) and `order` slice (page Kitchen) are the pattern. New here, generic and without code per page or route:

| Place | Holds |
|---|---|
| `cross.htmlrender.infra` | `HtmlRenderFilter` (the filter pair), `RenderServerClient`, `UiPageReceiver` (assembles a page), `PageTableCheck` (checks the Page table at boot) |
| `cross.devreload` | `RenderServerDevReload`, dev mode only |
| `src/main/resources/htmlrender/` | the two static error pages, English only |

**`ui-hono`**, the Render server, is a function over HTTP: envelope in, HTML out.

| File | Role |
|---|---|
| `src/server.ts` | `POST /render`, `POST /problem-text` (adds the translated `text` to problem details), `GET /health` |
| `src/shell.ts`, `src/pages.ts` | the full HTML document, with the Menu drawn from the Page table; the table, `uiPages satisfies Record<UiPage, PageEntry>` |
| `src/inbound.ts` | the only file that names `inbound-http-json-vm`'s sources; imports them in place |
| `src/main.ts`, `src/dev.ts` | the entries for production and for `npm run dev` |
| `browser/`, `static/` | the bundle `front.js` (`error-rules.ts`, the `form-problems` and `ui-events` extensions, the language switcher), which renders nothing and holds no texts; htmx, `hx-sse` and Bulma, vendored |
| `test/server.test.ts` | the Render server without Quarkus; `./mvnw verify` runs it |

It never calls Quarkus, decides nothing about access, and gets no credentials: only the `lang` cookie and `Accept-Language`. Its build also makes the assets, which `app-server` packages and Quarkus serves under `/assets/<version>/`.

**HTML or JSON.** Only `text/html` by name in `Accept` gets HTML; `curl`, `fetch()` and the wire tests get the JSON. The Receivers know nothing of HTML. So everyone who may open a page can also read its whole view model. An Action has no `@Produces` (without OpenAPI): htmx's `Accept: text/html` reaches it, and `@Produces(APPLICATION_JSON)` would make it answer `406`.

**Pages.** The `UiPage` enum is the Page table. The first constant is the default page, to which `/` redirects, and the Menu lists the constants in their order. Menu links are real links, boosted by `hx-boost:inherited="true"` on the `<nav>`. A Page URL answers a page envelope `{page, parts}`; the filter forwards it to the internal `/uipage/<name>`, which is a `404` from outside. HTML is a fragment only for `HX-Request: true` with an `HX-Request-Type` other than `full`; everything else gets the whole document.

**Failure.** No retry and no fallback:

| What happens | Status | htmx gets | a page load gets |
|---|---|---|---|
| the Render server is down, or over its 2 s (`render-server.timeout`) | `503` | problem details, so the banner shows | the static `5xx` page |
| a template throws | `500` | problem details | the static `5xx` page |
| a Receiver answers `4xx` or `5xx` | kept | its problem details | the static `4xx` or `5xx` page |
| `401`, `403`, a redirect | kept | untouched | untouched |

JSON answers go on without the Render server. The texts of problem details have a timeout of their own, 500 ms; without them a form shows the English `detail`.

**Texts** are translated by the Render server, per request. Templates call `t("<slice>.<component>.<element>", params)` from `infra/i18n.ts`, English in `src/main/messages/en.json`, each other language in a file beside it. The functions throw outside a request, so never call them when a module is loaded. A unit test of a template calls `useCatalogs(catalogs, () => ({language: "en", formatTag: "en"}))` in its setup.

**Push channel.** As with every UI: the shell opens `GET /ui-events` once, on an element with an `id` and `hx-preserve`, straight from Quarkus; a push is a UI event, and the components that show the changed data re-fetch. An Action broadcasts the event it sends in `HX-Trigger`. In dev mode only, `RenderServerDevReload` adds `DevReload`.

**Deployment**: one pod, two containers, both images from one build (`ui-hono/Dockerfile`, `app-server/src/main/docker/Dockerfile.jvm`, `kubernetes/deployment.yaml`, an example to adapt).
- The Service and the Ingress know Quarkus's port only. The Render server's port 3000 is in none.
- `ui-hono` has a readiness **and a liveness probe** on `/health`. Without the liveness probe nothing restarts a Render server that hangs, and the pod stays out of the Service for good.
- Both containers wait 5 s in `preStop`, so pages under way still find the Render server.
- Behind an Ingress that ends TLS, Quarkus needs its three proxy settings, `trusted-proxies` always among them: without it Quarkus believes the `X-Forwarded-*` of every client. On the container they are `QUARKUS_HTTP_PROXY_…` variables, `QUARKUS_HTTP_PROXY_TRUSTED_PROXIES` for the address; a plain `TRUSTED_PROXIES` belongs to Hono in front and does nothing here.

**Dev loop**: `./mvnw package` once, then `./mvnw quarkus:dev -pl app-server -am`, and in `ui-hono` `npm run dev`; open <http://localhost:8080>. A changed view model, route or page needs `./mvnw process-classes`.

**With OpenAPI** (`openapi=true`), the spec is the source of names and paths, and each page has a method on its feature's `*UiReceiver`: [references/openapi.md](references/openapi.md).

## Inputs

| Input | Default |
|---|---|
| project directory | the current directory |

**Never commit.** The changes are left for the user to review.

## Steps

1. **Check the precondition.** The project root must have `./ttaw` and `.tta-scaffolder.properties`. If either is missing, stop: the project was not made by the tta Scaffolder. Tell the user to generate a project with tta and move their code into it; other projects are not supported. Nothing is changed. Windows is not supported (`ttaw` is a POSIX shell script).

   Then read `.tta-scaffolder.properties`:
   - `ui=hono-behind` (before tta 2.0: `hono-behind=true`): it is there already. To add a page or component, follow [references/add-page.md](references/add-page.md); otherwise run the conformance check ([references/conformance-check.md](references/conformance-check.md)).
   - another UI (`htmx-hono`, `hono-in-front`, `jablona`): stop and say so; each has a skill of that name. A project has one HTML UI, and tta refuses to add a second.
   - `ui=none`: go on. With `scaffolder-version` before 1.16.1, that tta has no Hono behind: stop and say so.
2. **Get the reference patch.** Ask the user to commit or stash first if the working tree is not clean, so the result can be reviewed as one diff. Then:
   ```sh
   rm -rf target/tta
   mkdir -p target/tta
   ./ttaw diff --add hono-behind --target target/tta/render > target/tta/hono-behind.patch
   ```
   `target/tta/` is scratch inside the project: `target/` is git-ignored, and nothing is written outside the project. It starts empty because tta refuses a non-empty directory. Keep it until step 6's report is written, then delete it.
   Exit 2 is a usage error (for example, a UI is already present): show the message and stop. Exit 1: show the error and stop. A missing JBang means the user has to install it (<https://www.jbang.dev>). Done when the patch is written and you know what it changes: list its files with `git apply --numstat target/tta/hono-behind.patch`, and read the hunks of the files that exist already. The patch has over 11,000 lines, mostly vendored files; don't read it in full.
3. **Apply it with judgment.**
   - Run `git apply --3way target/tta/hono-behind.patch`. Files the user never changed apply cleanly; resolve every conflict by hand so the result has both the user's edits and the Technique's.
   - **Copy vendored and generated files from `target/tta/render`**, never from the patch text: both `package-lock.json`, and everything under `ui-hono/static/`. Compare them byte for byte afterwards.
   - Watch the shared files the user may have edited: the parent `pom.xml` (two modules, `ui-hono` before `app-server`), `app-server/pom.xml` (the dependencies, and a `<resources>` block: if the user has one, add the `ui-hono/dist/web` entry to it), `application.properties` (one line per key), `ArchitectureTest` and `QuarkusConventionsTest` (keep the user's rules), `.gitignore`, `README.md` (how to run, the Architecture links, the sections on messages and on Kubernetes; keep the user's sections).
   - **`quarkus-smallrye-health` twice.** The patch adds it to `app-server/pom.xml`. If the user has it already, the file now has it twice, also when git reports no conflict there or a conflict shows only one of them. Delete one, then count: `grep -c quarkus-smallrye-health app-server/pom.xml` must print `1`. No build finds it: Maven only warns about a duplicate.
   - **What runs the app today?** Quarkus keeps its port and every client of the JSON API goes on as before, but wherever the app runs, the Render server now has to run too: without it every page is a `503`, while the health check stays green. Look for the user's own Dockerfile, Compose, Kubernetes, systemd and CI files. Never overwrite one with tta's example. Add the Render server to theirs by the rules under **Deployment** above, or, where that is a decision of theirs, leave the file and report it. In separate containers of a Compose file, Quarkus finds it by `RENDER_SERVER_URL=http://<service>:3000`, and its port is not published. If port 3000 is taken, set `PORT` for the Render server and `render-server.url` for Quarkus.
   - **The user's own static files.** `quarkus.http.static-resources.max-age=365D` holds for every static file, not only `/assets/`: a file of the user's under `META-INF/resources` is from now on cached by browsers for a year, as `immutable`, instead of a day. Look for such files. Keep the setting, which the assets need, and report each file whose URL stays the same when its content changes.
   - **The user's own URLs.** `/` now redirects to the default page, and `/restaurant`, `/tables`, `/kitchen`, `/uiroute/…`, `/uipage/…`, `/ui-events` and `/assets/…` are taken; the Actions take `/reservations` and `/tables/{number}/…`. An `index.html` of the user's in `META-INF/resources` takes `/`, and `HonoBehindConventionsTest` fails on it. If their project serves something at one of these, ask which wins, and report it.
   - **A renamed or deleted slice** the patch builds on (`reservation`, `order`): apply the page's Receivers against the renamed Handler. For a deleted slice, leave its page out, remove its names from `UiPage`, `UiRouteName`, `UiEventName`, `routes.ts` and `api.ts` and its codes from every file in `src/main/messages/`, remove what embeds its components (the occupied tables load the `order` slice's `TableOrders`), adapt `HtmlRenderTest`, and say so. The first `UiPage` constant left is the default page: pick it with the user. `ui-hono` needs no change.
   - **User rules on the JSON API.** Without the validation Technique, `ReservationActionReceiver` and `OrderActionReceiver` have their own demo `validate()`, copies of tta's original rules. If the user added a rule to `ReservationReceiver.validate()` or `OrderReceiver.validate()` (for example at most 20 persons), the form would not enforce it. Add the same rule to the form's `validate()`, and the matching attribute to the constraints in its `*FormVM` (`"max", "20"`), so the browser blocks it too; the test of the form's Field constraints (`ReservationUiTest`, `OrderUiTest`) compares the whole map and gets the attribute as well. With `openapi=true`, state it in the form's schema in the spec too. Suggest the validation skill, which puts such rules on the domain value once. With validation present nothing needs copying.
   - **Test data** in the new tests that clashes with a user rule: change it to a value valid under the user's rule. Do not weaken the rule.
   - **The user's own slices** get no page from the patch. Offer them afterwards through [references/add-page.md](references/add-page.md).
   - Apply the `.tta-scaffolder.properties` hunk (`ui=hono-behind`), so the recorded Choices stay right.

   Done when no conflict markers or `*.rej` files are left.
4. **Check conformance.** Go through the 27 rows of the checklist below against the changed project, one by one. The Build column says what `./mvnw verify` checks, as long as the named test is there, not `@Disabled` and not weakened; a row that names no test is checked by `HonoBehindConventionsTest` in `app-server`. Give a `yes` row the verdict `build` (`| <#> | <check, shortened> | build |`); step 5's green build confirms it, and a test that fails there is a finding, fixed like any other. Check the by-hand part of a `part` row and give it `clean` or `finding`. Where a row compares files, compare with the reference render in `target/tta/check` (what tta generates with this UI: `./ttaw target/tta/check --choices .tta-scaffolder.properties --non-interactive`; ignore its `.git`). Fix a finding in what this skill added or merged now; leave a finding in the user's own code for the report. The output of this step is the filled-in table: one line per row, `| <#> | <check, shortened> | clean |` (also for a row that does not apply), or `| <#> | <check, shortened> | finding (<severity>): <file:line>, fixed / left for the user |`. A row with several findings stays one line that starts with `finding`, with the places separated by `;`. Done when the table has all 27 rows, each `clean`, `finding` or `build`, and no major finding is left in what this skill changed.

   With `openapi=true`, rows 1 to 6, 12 and 13 read as in [references/openapi.md](references/openapi.md#the-checklist).

   | # | Check | Severity | Build |
   |---|---|---|---|
   | 1 | `pages` in `ui-hono/src/pages.ts` lacks `satisfies Record<UiPage, PageEntry>`, or `routes` in `routes.ts` lacks `satisfies Record<UiRouteName, RouteDefinition>` | major | yes |
   | 2 | a hand-written TypeScript type for a view model, in either module | major | part: a type named `*VM`; by hand: a view-model type with another name |
   | 3 | a literal URL in `hx-post`, `hx-put`, `hx-patch` or `hx-delete` instead of a call on an API client from `api.ts` | major | yes |
   | 4 | an `hx-*` verb that differs from the HTTP annotation of the Java method its URL comes from | major | yes |
   | 5 | an `*ActionReceiver` method that returns anything but `Response`; or has `@Produces(APPLICATION_JSON)`, on the method or the class: htmx's `Accept: text/html` gets a `406` | major | part: the return type; `HtmlRenderTest` sends the browser's `Accept` to `POST /reservations` only; by hand: `@Produces` on every other |
   | 6 | a literal URL in `hx-get`, or a literal event name in `hx-trigger`, instead of `nameUrl`/`nameIdUrl`/`eventName` | minor | yes |
   | 7 | an Action that answers success with a body to swap instead of 204 + `HX-Trigger` (or `HX-Redirect`); or an error that is not problem details from `ProblemResponse` | minor | part: the errors (`ArchitectureTest.json_vm_answers_errors_through_problem_response`); by hand: the success answer |
   | 8 | a Receiver that knows of HTML: it has `@Produces(TEXT_HTML)`, calls `RenderServerClient`, or reads `Accept`, `HX-Request` or the language | major | — |
   | 9 | the Render server does more than render: a Page URL or route name written in `ui-hono`, a handler for one page, a call to Quarkus or anything else, business logic, an access rule | major | part: a literal name; by hand: `src/server.ts` against the reference |
   | 10 | `raw()` on data that may come from a view model, or `String(` on a template result outside `render.ts` and `shell.ts` | major | yes |
   | 11 | a template that imports from another feature slice, instead of loading that part by its route name (`hx-get="${nameIdUrl("TableOrders", …)}" hx-trigger="load"`). `app/routes.ts`, which imports the templates of every slice, is as tta generates it: clean | major | — |
   | 12 | a page outside the Page table: a Menu entry or a link written into `shell.ts`; `/` going anywhere but to the first entry; a component route's URL pushed (`hx-push-url`) or used in `HX-Redirect`; a link that `hx-get`s a page instead of `<a href="<Page URL>">`; the `<nav>` with plain `hx-boost="true"`, which boosts nothing in htmx 4 (none at all is the project's choice: clean) | major | part: the redirect (`HtmlRenderTest`), pushed URLs and the Menu's boost (`server.test.ts`); by hand: the rest |
   | 13 | the filter pair: HTML for a wildcard `Accept`, a fragment for anything but `HX-Request: true` with an `HX-Request-Type` other than `full`, `Vary` or `Cache-Control: private` missing, `/uipage/…` reachable from outside, code for one page or route in it, a thread blocked while the Render server works (`await()`, `join()`) | major | part: `HtmlRenderTest`; by hand: `HtmlRenderFilter` against the reference |
   | 14 | the client: the answer's body read outside the callback that sends the request, which loses answers (an empty `200`); `@Singleton` instead of `@ApplicationScoped`; Vert.x's default pool of 5 connections; no timeout over the whole exchange, or one timeout for rendering and problem texts; a retry; a credential or another cookie or header passed on | major | part: lost bodies, timeouts and credentials (`HtmlRenderTest`); by hand: `RenderServerClient` against the reference |
   | 15 | failure: a stack trace or a `200` for a failed template; a page load that gets problem details, or htmx an error page; a `401`, `403` or redirect that is rendered or replaced | major | part: `HtmlRenderTest`; by hand: `401`, `403` and redirects, which no test sends |
   | 16 | access: a page with a rule (`quarkus.http.auth.permission.*`, `@RolesAllowed`) whose component routes `/uiroute/…` have none, though they answer the same data; a view model with data its user may not see, hidden only by the template: the same URL answers it as JSON | major | — |
   | 17 | the assets: a page or an asset of the UI in `META-INF/resources` of `app-server` or `inbound-http-json-vm`; an asset outside `/assets/<version>/` or without `immutable`; Bulma, htmx or a font from a CDN, unless the project deliberately uses another CSS framework | minor | part: the copies, Bulma and the cache header (`HtmlRenderTest`); by hand: anything else the shell loads from elsewhere |
   | 18 | the shell's scripts: htmx, `hx-sse.js`, then the bundle, none `defer`red, `async` or a module; an inline script in the `<body>`, which a boosted swap runs again | major | part: order and attributes; by hand: inline scripts |
   | 19 | the browser's error rules: a `4xx` or `5xx` swapped or pushed; a `401` that does not load the page anew; a `403` without the banner; `return false` from a hook; a form without `hx-swap="none"` or `[data-form-problems]`, or with `hx-status` | major | part: `noSwap`, the push and the forms; by hand: `browser/error-rules.ts` against the reference |
   | 20 | the browser bundle renders or translates: a template, `render`, `routes`, `infra/i18n.ts` or a Message catalog imported in `ui-hono/browser/` | major | — |
   | 21 | a component that re-fetches on a UI event `from:body` without `hx-sync="this:queue last"`, or that lists `ChannelOpened` and swaps with `outerHTML`; one that shows changed data but does not list `ChannelOpened`; a form's wrapper that lists `ChannelOpened` or its event `from:body`; a form or self-loading part inside a re-fetching component without `hx-morph-skip-children`; an Action that sends `HX-Trigger` without broadcasting the event | minor | part: `queue last` and `outerHTML`; by hand: the rest |
   | 22 | the push channel: not opened exactly once in the shell with an `id` and `hx-preserve`; `hx-ui-events.ts` without `ctx.request.cache = "no-store"` (in Firefox only one tab gets a channel; tta generates it since 2.0, but in an older project its absence is a finding too) or without the retry of the first connect; `UiEventsSSE` without `X-Accel-Buffering: no`. With a login, also a `401` that is retried ([When the first connect fails](https://github.com/svene/2026-12-06_tta/blob/main/docs/techniques/server-push/htmx.md#when-the-first-connect-fails)) | major | part: the element, and the header (`UiEventsSSETest`); by hand: `hx-ui-events.ts` against the reference |
   | 23 | text outside the Message catalog: a literal text in a template or `shell.ts`, an English default beside a code, a sentence composed in a view model, a code built from parts; a code of `en.json` missing in another language file. The two static error pages are English by design: clean | minor | part: `tsc` for unknown codes, and a build warning for missing translations; by hand: the rest |
   | 24 | where the language comes from: `infra/i18n.ts` importing from hono, `t` or a format called when a module is loaded, `t` with a fallback instead of the error outside a request, a text of the bundle that does not come from `#error-banner` | major | part: the errors of `t` (`ui-hono/test/i18n.test.ts`); by hand: the imports and the bundle |
   | 25 | the build and dev mode: `typecheck` missing in either module or bound after `verify`; `ui-hono`'s `test` execution missing, or `server.test.ts` or `HtmlRenderTest` weakened against the reference; `hono` in different versions in the two `package.json`; the Node version of `ui-hono/Dockerfile` differing from `ui-hono/pom.xml`; a `cross.devreload` class without `@IfBuildProfile("dev")`; build output (`node/`, `node_modules/`, `dist/`, `generated/`) not git-ignored, or committed | major | part: `typecheck`, the dev profile and `.gitignore`; by hand: the rest |
   | 26 | the deployment, in `kubernetes/`, `application.properties` or the user's own files: the Render server's port in a Service, an Ingress or published by Compose; `ui-hono` without a liveness probe, or either container without a readiness probe or `preStop`; the two in different pods or versions; `main.ts` without the `SIGTERM` handler or its 5-second limit; `proxy-address-forwarding` without `trusted-proxies`, or with a range wider than the Ingress's: a client can then forge its address, host and scheme | major | — |
   | 27 | the README's `## Architecture` section lacks the links to Hono behind and Hono behind with Quarkus, or they were changed from the generated version | minor | part: the links; by hand: changed from the generated version |
5. **Verify.** Run `./mvnw verify`. The first build downloads Node and the npm packages. It also checks the fixes from step 4. Done when the build is green. If the project has `e2e-playwright/`, run `npm test` there too.
6. **Report:**
   - the conformance check: the filled-in table from step 4, all 27 rows, as it is;
   - what was added: the modules `inbound-http-json-vm` and `ui-hono`, the pages Restaurant, Tables and Kitchen with the Menu, the push channel, the texts in English and German, the health extension, the Dockerfiles and the Kubernetes example, the tests, the `.gitignore` entries and the README sections;
   - what was adapted: every file where the patch did not apply as is, each user rule copied into the form, each test value changed;
   - behaviour changes: **the app is now two processes**, and without the Render server every page is a `503` while JSON and `/q/health` go on; what `/` and the Page URLs now serve; **the user's static files that browsers now cache for a year**, by name; any rule the user's code now enforces on a new path;
   - the user's deployment files: each one changed, and each that still starts Quarkus alone;
   - how to run it: the dev loop above; packaged, `java -jar app-server/target/quarkus-app/quarkus-run.jar` and `node ui-hono/dist/server.mjs`, then <http://localhost:8080>.

   Mention that the `reservation` slice is the pattern for a real page ([references/add-page.md](references/add-page.md)), and that browser tests come with the playwright skill.
