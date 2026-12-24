---
name: jablona
description: Add an htmx 4 UI rendered in Quarkus by Jablona templates, HTML written in Java (the modules inbound-http-json-vm and ui-browser), to a Quarkus project made by the tta Scaffolder, by applying the patch from `./ttaw diff --add jablona` to the user's code with judgment. The same URL answers a {route, vm} JSON envelope, or HTML to a browser; there is no second server and no Node in production. Use when the user asks for Jablona, .jablona templates, server-rendered HTML in Java, a new page or component in such a project, or a Jablona conformance check in a tta project.
---

# Jablona

Gives a tta project an HTML UI rendered inside Quarkus, keeping every change the user has made since generating it. The Receivers answer JSON **envelopes** `{route, vm}`; for a caller that asks for `text/html`, a filter pair in the same process turns them into HTML with **Jablona** templates: Java with one addition, the expression `` html`…${…}…` ``, translated to a class in the build.

tta's templates are the only source of the code; this skill fetches them as a patch for exactly this project, applies it, and does the part a patch can't: merging into files the user changed, and reporting what that changed.

Arguments: `$ARGUMENTS`

## The technique

The rules and the background are defined in the tta repo: [the Technique](https://github.com/svene/2026-12-06_tta/blob/main/docs/techniques/jablona/README.md), [with Quarkus](https://github.com/svene/2026-12-06_tta/blob/main/docs/techniques/jablona/quarkus.md) and [ADR 0013](https://github.com/svene/2026-12-06_tta/blob/main/docs/adr/0013-jablona.md). This section is how tta generates it.

**`inbound-http-json-vm`** holds the whole UI but the browser code. tta's `reservation` slice (pages Restaurant and Tables) and `order` slice (page Kitchen) are the pattern.

| Place | Holds |
|---|---|
| `feature.<x>` | the template `<Route>.jablona` next to its `<Route>VM`; the `<X>UiReceiver`, which pairs route, view model and template in a `UiComponent`; the `<X>ActionReceiver` (204 + `HX-Trigger`, or problem details); `<X>Texts` for sentences several templates share |
| `cross.htmlrender.app` | the enums `UiRouteName`, `UiEventName` and `UiPage`; `UiPage` is the Page table |
| `cross.htmlrender.infra` | `HtmlRenderFilter` (the filter pair), `HtmlRenderer`, `Shell.jablona`, `UiPageReceiver`, `ActionUrl`, `FieldAttributes`, `UiEventsSSE`; generic, no code per page or route |
| `cross.devreload` | `QuarkusDevReload`, dev mode only |
| `src/main/resources/messages/` | the Message catalogs, `en.json` and one file per other language |
| `src/main/resources/htmlrender/` | the two static error pages |

**`ui-browser`** has no template and no text: `browser/` is the bundle `front.js` (`error-rules.ts`, the `form-problems` and `ui-events` extensions, the language switcher), `static/` is htmx, `hx-sse` and Bulma, vendored. Node builds it; `app-server` packages the result under `/assets/<version>/`.

**HTML or JSON.** Only `text/html` by name in `Accept` gets HTML; `curl`, `fetch()` and the wire tests get the JSON. The Receivers know nothing of HTML. So everyone who may open a page can also read its whole view model.

**Pages.** The first `UiPage` constant is the default page, to which `/` redirects, and the Menu lists the constants in their order. Menu links are real links, boosted by `hx-boost:inherited="true"` on the `<nav>`. A Page URL answers a fragment only for `HX-Request: true` with an `HX-Request-Type` other than `full`; everything else gets the whole document.

**Templates** are classes with static methods, `static Html render(<Route>VM vm)`. The compiler checks the view model and the texts; names come from Java:
- a route's URL is `UiRouteName.X.url()` or `.url(id)`, an event `${X}` of `UiEventName`;
- an Action's URL is `actionUrl(<X>ActionReceiver.class, "<method>", …)`, built from the Receiver's `@Path`s. The method is a string: `JablonaConventionsTest`, not the compiler, finds a misspelt one;
- Jablona escapes each value for its place. `raw(…)` is forbidden.

**Texts** are methods of the generated `Msg`, one per code of `en.json`, with a type per parameter: `Msg.orderKitchenLine(Msg.item(…), Msg.quantity(…))`, not `t("…")`. `Msg` and `Texts` work only inside `Texts.in(language, …)`, which the filter calls per request, in the language of the `lang` cookie or `Accept-Language`. Elsewhere they throw: Receivers, view models and the core carry codes and data. The bundle's few texts come as `data-` attributes of `#error-banner`.

**Failure.** A template that throws is a `500`, logged as `RENDER_FAILED`: problem details for htmx, a static error page for a page load. A `4xx` or `5xx` of a Receiver takes the same two forms; `401`, `403` and redirects pass untouched. No timeout protects Quarkus from a template that never ends.

**Push channel.** As with every UI: the shell opens `GET /ui-events` once, on an element with an `id` and `hx-preserve`; a push is a UI event, and the components that show the changed data re-fetch. An Action broadcasts the event it sends in `HX-Trigger`.

**Dev loop**: `./mvnw compile quarkus:dev -pl app-server -am`, then <http://localhost:8080>. `compile` is needed, because Maven generates `Msg` and the templates' classes. The open page reloads by itself: while one is open, `QuarkusDevReload` sends Quarkus a request twice a second, so it notices changes, and pages reload when `DevReload` brings a new id. A new template, Message code or language needs a restart of dev mode. For the browser code, run `npm run dev` in `ui-browser` beside it.

**With OpenAPI** (`openapi=true`), the spec is the source of names and paths, and each `*Envelope` names its template in `render()`: [references/openapi.md](references/openapi.md).

## Inputs

| Input | Default |
|---|---|
| project directory | the current directory |

**Never commit.** The changes are left for the user to review.

## Steps

1. **Check the precondition.** The project root must have `./ttaw` and `.tta-scaffolder.properties`. If either is missing, stop: the project was not made by the tta Scaffolder. Tell the user to generate a project with tta and move their code into it; other projects are not supported. Nothing is changed. Windows is not supported (`ttaw` is a POSIX shell script).

   Then read `.tta-scaffolder.properties`:
   - `ui=jablona`: it is there already. To add a page or component, follow [references/add-page.md](references/add-page.md); otherwise run the conformance check ([references/conformance-check.md](references/conformance-check.md)).
   - another UI (`htmx-hono`, `hono-in-front`, `hono-behind`): stop and say so; `htmx-hono` and `hono-in-front` have a skill of that name. A project has one HTML UI, and tta refuses to add a second.
   - `ui=none`: go on. With `scaffolder-version` before 2.0, that tta has no Jablona: stop and say so.
2. **Get the reference patch.** Ask the user to commit or stash first if the working tree is not clean, so the result can be reviewed as one diff. Then:
   ```sh
   rm -rf target/tta
   mkdir -p target/tta
   ./ttaw diff --add jablona --target target/tta/render > target/tta/jablona.patch
   ```
   `target/tta/` is scratch inside the project: `target/` is git-ignored, and nothing is written outside the project. It starts empty because tta refuses a non-empty directory. Keep it until step 6's report is written, then delete it.
   Exit 2 is a usage error (for example, a UI is already present): show the message and stop. Exit 1: show the error and stop. A missing JBang means the user has to install it (<https://www.jbang.dev>). Done when the patch is written and you know what it changes: list its files with `git apply --numstat target/tta/jablona.patch`, and read the hunks of the files that exist already. The patch has about 9,000 lines, over a third of them vendored files; don't read it in full.
3. **Apply it with judgment.**
   - Run `git apply --3way target/tta/jablona.patch`. Files the user never changed apply cleanly; resolve every conflict by hand so the result has both the user's edits and the Technique's.
   - **Copy vendored and generated files from `target/tta/render`**, never from the patch text: `ui-browser/package-lock.json` and everything under `ui-browser/static/`. Compare them byte for byte afterwards.
   - Watch the shared files the user may have edited: the parent `pom.xml` (two modules, `ui-browser` before `app-server`), `app-server/pom.xml` (three dependencies, and a `<resources>` block: if the user has one, add the `ui-browser/dist/web` entry to it), `ArchitectureTest` and `QuarkusConventionsTest` (keep the user's rules), `.gitignore`, `README.md` (the dev-mode command, the Architecture links, the section on messages; keep the user's sections).
   - **`application.properties`: one line per key.** If the user already sets `quarkus.live-reload.watched-resources`, join the two lists in one line: of two lines with the same key, one is silently lost.
   - **The user's own static files.** `quarkus.http.static-resources.max-age=365D` holds for every static file, not only `/assets/`: a file of the user's under `META-INF/resources` is from now on cached by browsers for a year, as `immutable`, instead of a day. Look for such files. Keep the setting, which the assets need, and report each file whose URL stays the same when its content changes.
   - **The user's own URLs.** `/` now redirects to the default page, and `/restaurant`, `/tables`, `/kitchen`, `/uiroute/…`, `/uipage/…`, `/ui-events` and `/assets/…` are taken; the Actions take `/reservations` and `/tables/{number}/…`. An `index.html` of the user's in `META-INF/resources` takes `/`, and `JablonaConventionsTest` fails on it. If their project serves something at one of these, ask which wins, and report it.
   - **A renamed or deleted slice** the patch builds on (`reservation`, `order`): apply the page's Receivers against the renamed Handler. For a deleted slice, leave its page out, remove its names from `UiPage`, `UiRouteName` and `UiEventName` and its codes from every file in `messages/`, remove what embeds its components (the occupied tables load the `order` slice's `TableOrders`), adapt `HtmlRenderTest`, and say so. The first `UiPage` constant left is the default page: pick it with the user.
   - **User rules on the JSON API.** Without the validation Technique, `ReservationActionReceiver` and `OrderActionReceiver` have their own demo `validate()`, copies of tta's original rules. If the user added a rule to `ReservationReceiver.validate()` or `OrderReceiver.validate()` (for example at most 20 persons), the form would not enforce it. Add the same rule to the form's `validate()`, and the matching attribute to the constraints in its `*FormVM` (`"max", "20"`), so the browser blocks it too; the test of the form's Field constraints (`ReservationUiTest`, `OrderUiTest`) compares the whole map and gets the attribute as well. With `openapi=true`, state it in the form's schema in the spec too. Suggest the validation skill, which puts such rules on the domain value once. With validation present nothing needs copying.
   - **Test data** in the new tests that clashes with a user rule: change it to a value valid under the user's rule. Do not weaken the rule.
   - **The user's own slices** get no page from the patch. Offer them afterwards through [references/add-page.md](references/add-page.md).
   - Apply the `.tta-scaffolder.properties` hunk (`ui=jablona`), so the recorded Choices stay right.

   Done when no conflict markers or `*.rej` files are left.
4. **Check conformance.** Go through the 24 rows of the checklist below against the changed project, one by one. The Build column says what `./mvnw verify` checks, as long as the named test is there, not `@Disabled` and not weakened; a row that names no test is checked by `JablonaConventionsTest` in `app-server`. Give a `yes` row the verdict `build` (`| <#> | <check, shortened> | build |`); step 5's green build confirms it, and a test that fails there is a finding, fixed like any other. Check the by-hand part of a `part` row and give it `clean` or `finding`. Where a row compares files, compare with the reference render in `target/tta/check` (what tta generates with this UI: `./ttaw target/tta/check --choices .tta-scaffolder.properties --non-interactive`; ignore its `.git`). Fix a finding in what this skill added or merged now; leave a finding in the user's own code for the report. The output of this step is the filled-in table: one line per row, `| <#> | <check, shortened> | clean |` (also for a row that does not apply), or `| <#> | <check, shortened> | finding (<severity>): <file:line>, fixed / left for the user |`. Done when the table has all 24 rows, each `clean`, `finding` or `build`, and no major finding is left in what this skill changed.

   With `openapi=true`, rows 1, 4, 5, 6 and 12 read as in [references/openapi.md](references/openapi.md#the-checklist).

   | # | Check | Severity | Build |
   |---|---|---|---|
   | 1 | a route whose view model and template the compiler does not hold together: a `UiComponent<Object>`, a cast or `@SuppressWarnings` in an `*UiReceiver`, a second place that maps routes to templates | major | — |
   | 2 | a Receiver that knows of HTML: it returns `Html`, calls a template, has `@Produces(TEXT_HTML)`, or reads `Accept`, `HX-Request` or the language | major | — |
   | 3 | `raw(…)` or `new Html(…)`; `value()` or `toString()` on a template's `Html` outside `HtmlRenderFilter` | major | yes |
   | 4 | a mutation attribute without `actionUrl(…)`, or naming a method that does not exist or has another verb | major | yes |
   | 5 | a form whose fields are not exactly the `@FormParam`s of its Action | major | yes |
   | 6 | an `*ActionReceiver` method that returns anything but `Response`; or has `@Produces(APPLICATION_JSON)`, on the method or the class: htmx's `Accept: text/html` gets a `406` | major | part: the return type; `HtmlRenderTest` sends the browser's `Accept` to two Actions of the `reservation` slice only; by hand: `@Produces` on every other |
   | 7 | a literal route URL in `hx-get`, a literal event name in `hx-trigger`, or a Page URL or route name written out in a template or in `ui-browser` | minor | yes |
   | 8 | an Action that answers success with a body to swap instead of 204 + `HX-Trigger` (or `HX-Redirect`); or an error that is not problem details from `ProblemResponse` | minor | part: the errors (`ArchitectureTest.json_vm_answers_errors_through_problem_response`); by hand: the success answer |
   | 9 | a template that uses a class of another feature slice, instead of loading that part by its route name | major | yes (`ArchitectureTest.triptych_architecture_is_respected`) |
   | 10 | a template that reads anything but its view model, the texts and the names: a Handler, `CDI.current()`, `Arc`, configuration, the clock, a file, the network | major | — |
   | 11 | logic beyond a choice or a loop inside a template, instead of a Java method on the view model or next to the template | minor | — |
   | 12 | a page outside the Page table: a Menu entry or a link to a page written into `Shell.jablona`; `/` going anywhere but to the first entry; a component route's URL pushed (`hx-push-url`) or used in `HX-Redirect`; a link that `hx-get`s a page instead of `<a href="${UiPage.X.path()}">`; the `<nav>` with plain `hx-boost="true"`, which boosts nothing in htmx 4 (none at all is the project's choice: clean) | major | part: the redirect (`HtmlRenderTest`) and pushed URLs; by hand: the rest |
   | 13 | the filter pair: HTML for a wildcard `Accept`, a fragment for anything but `HX-Request: true` with an `HX-Request-Type` other than `full`, `Vary` or `Cache-Control: private` missing, `/uipage/…` reachable from outside, code for one page or route in it | major | part: `HtmlRenderTest`; by hand: `HtmlRenderFilter` against the reference |
   | 14 | failure: a stack trace or a `200` for a failed template; a page load that gets problem details, or htmx an error page; a `401`, `403` or redirect that is rendered | major | part: `HtmlRenderTest`; by hand: `401`, `403` and redirects, which no test sends |
   | 15 | access: a page with a rule (`quarkus.http.auth.permission.*`, `@RolesAllowed`) whose component routes `/uiroute/…` have none, though they answer the same data; a view model with data its user may not see, hidden only by the template: the same URL answers it as JSON | major | — |
   | 16 | the assets: a page or an asset of the UI in `META-INF/resources` of `app-server` or `inbound-http-json-vm`; an asset outside `/assets/<version>/` or without `immutable`; Bulma, htmx or a font from a CDN, unless the project deliberately uses another CSS framework | minor | part: the copies, Bulma and the cache header (`HtmlRenderTest`); by hand: anything else the shell loads from elsewhere |
   | 17 | the shell's scripts: htmx, `hx-sse.js`, then the bundle, none `defer`red, `async` or a module; an inline script in the `<body>`, which a boosted swap runs again | major | part: order and attributes; by hand: inline scripts |
   | 18 | the browser's error rules: a `4xx` or `5xx` swapped or pushed; a `401` that does not load the page anew; a `403` without the banner; `return false` from a hook; a form without `hx-swap="none"` or `[data-form-problems]`, or with `hx-status` | major | part: `noSwap`, the push and the forms; by hand: `browser/error-rules.ts` against the reference |
   | 19 | a component that re-fetches on a UI event `from:body` without `hx-sync="this:queue last"`, or that lists `ChannelOpened` and swaps with `outerHTML`; one that shows changed data but does not list `ChannelOpened`; a form's wrapper that lists `ChannelOpened` or its event `from:body`; a form or self-loading part inside a re-fetching component without `hx-morph-skip-children`; an Action that sends `HX-Trigger` without broadcasting the event | minor | part: `queue last` and `outerHTML`; by hand: the rest |
   | 20 | the push channel: not opened exactly once in the shell with an `id` and `hx-preserve`; `hx-ui-events.ts` without `ctx.request.cache = "no-store"` (in Firefox only one tab gets a channel) or without the retry of the first connect; `UiEventsSSE` without `X-Accel-Buffering: no`. With a login, also a `401` that is retried ([When the first connect fails](https://github.com/svene/2026-12-06_tta/blob/main/docs/techniques/server-push/htmx.md#when-the-first-connect-fails)) | major | part: the element, and the header (`UiEventsSSETest`); by hand: `hx-ui-events.ts` against the reference |
   | 21 | text outside the Message catalog: a literal text in a template, the shell or `ui-browser`, a sentence composed in a view model or from parts of other messages; a code of `en.json` missing in another language file | minor | part: the compiler for unknown codes and wrong parameters, and a build warning for missing translations; by hand: the rest |
   | 22 | where the language is known: `Msg`, `Texts` or a format used in a Receiver, a view model's factory, a static field or the core; `Texts.in` called anywhere but in `HtmlRenderFilter` and tests | major | — (they throw at run time, where a test gets there) |
   | 23 | the build and dev mode: `typecheck` missing or bound after `verify`; the `generate-messages` execution or `jablona-maven-plugin` missing in a module with templates; a generated class (`Msg`, a template's) copied into `src/`; `ui-browser` output not git-ignored, or committed; a `cross.devreload` class without `@IfBuildProfile("dev")`; `jablona-quarkus` missing in `app-server`; a language file missing in `quarkus.live-reload.watched-resources`, or that key set twice | major | part: `typecheck`, `.gitignore` and the dev profile; by hand: the rest |
   | 24 | the README's `## Architecture` section lacks the links to Jablona and Jablona with Quarkus, or they were changed from the generated version | minor | part: the links; by hand: changed from the generated version |
5. **Verify.** Run `./mvnw verify`. The first build downloads Node and the npm packages. It also checks the fixes from step 4. **After a change in `ui-browser`, run `./mvnw clean verify`**: the new bundle gets a new asset version, the old one stays in `app-server/target/classes`, and `HtmlRenderTest.theAssetsOfThePage_areServedForGood` fails on finding two. `clean` in the root also deletes `target/tta`: render `target/tta/check` again if you still need it. Done when the build is green. If the project has `e2e-playwright/`, run `npm test` there too.
6. **Report:**
   - the conformance check: the filled-in table from step 4, all 24 rows, as it is;
   - what was added: the modules `inbound-http-json-vm` and `ui-browser`, the pages Restaurant, Tables and Kitchen with the Menu, the push channel, the texts in English and German, the tests, the `.gitignore` entries and the README sections;
   - what was adapted: every file where the patch did not apply as is, each user rule copied into the form, each test value changed;
   - behaviour changes: what `/` and the Page URLs now serve; **the user's static files that browsers now cache for a year**, by name; any rule the user's code now enforces on a new path; the jar is about 15 MB larger (ICU4J, for the texts);
   - how to run it: dev mode is now `./mvnw compile quarkus:dev -pl app-server -am`, also in the user's own scripts; packaged, `java -jar app-server/target/quarkus-app/quarkus-run.jar`, one process without Node.

   Mention that the `reservation` slice is the pattern for a real page ([references/add-page.md](references/add-page.md)), that IntelliJ shows a `.jablona` file as plain text without Jablona's plugin, a prototype, and that browser tests come with the playwright skill.
