# Add a page or component

For a tta project with `ui=htmx-hono`. A page is an entry of the Page table: a Page URL, a title and one or more component routes, usually one `<X>Page` that composes others. tta's `reservation` slice (in `inbound-http-json-vm`, plus its Handler in `core`) is the pattern: follow its files' shape, or their copy in the reference render if the user changed them (`./ttaw target/tta/check --choices .tta-scaffolder.properties --non-interactive`, after `rm -rf target/tta/check` (tta refuses a non-empty directory; `target/` is git-ignored)). `<x>` is the feature and `<X>` its class prefix; one feature can own several pages and routes.

These steps are for tta 2.x without OpenAPI. With `openapi=true`, steps 3, 5, 6, 7 and 9 change: read [openapi.md](openapi.md#a-new-page) first. In a project from an older tta, follow the shape of its own pages where they differ from the steps.

## Steps

1. **Confirm.** Pick the feature with the user, then show one line and wait for a yes: `<X> in feature.<x>: page /<x> "<title>", routes <X>Page, <X>…; actions <METHOD> /<x>/… → 204 + HX-Trigger <X>…|HX-Redirect <Page URL>|400|409; test <X>UiTest`.
2. **Handler.** In `core`, the feature's Handler gets the reads and writes the page needs. A feature that does not exist yet starts with the triptych skill's feature-slice procedure.
3. **Names**, in `cross.htmlrender.app`:
   - each route in `UiRouteName` and each event in `UiEventName`, prefixed with `<X>`;
   - for a page, a constant in `UiPage`: `<X>("/<x>", "<x>.page.title", PageRoute.of(UiRouteName.<X>Page))`. Its Page URL is a plain path; it may share its path with an Action (GET page, POST Action). The Menu follows the order of the constants, and the first is the default page. A component that is not a page of its own needs no constant.
4. **View models.** One `*VM` record per route in `inbound-http-json-vm`'s `feature.<x>`, `@RegisterForReflection`. A page VM composes its components' VMs. It carries data only: ids, numbers, a status in lower case, ISO instants; never a composed sentence. A form VM carries `Map<String, Map<String, String>> constraints`, input attributes per field, in one constant `EMPTY`; no entered values, no errors. Without validation the map is a copy of the Action's `validate()` by hand; with it, `constraints` and `messages` come from the domain value, as the validation skill's `boundaries/http-json-vm.md` describes.
5. **Reads.** A `<X>UiReceiver` (`@ApplicationScoped`, `implements UiRouteSource`) maps each new route to a function of the query parameters that builds its VM. For one entity, read `query.getFirst("id")`, with a `NotFoundException` for an unknown or malformed one; the template's URL is `nameIdUrl(...)`.
6. **Writes.** A `<X>ActionReceiver` with a literal `@Path("/<x>")` and `@RunOnVirtualThread`. Each method is annotated with the HTTP verb its `hx-*` attribute will use, takes its fields as `@FormParam String`, and returns `Response`:
   - success: `Response.noContent()` with `HtmxHeaders.HX_TRIGGER` set to a `UiEventName`; before it, `uiEventsSSE.broadcast(<the same event>, <id>)`, so every other open page shows the change too. Or `HX_REDIRECT` with a Page URL to navigate, never a `/uiroute/…` URL
   - invalid input: `ProblemResponse.invalidInput(LOG, "<OP>_FORM_INVALID", violations)`, with a `FieldViolation` per field
   - a Business rule: 409 through `ProblemResponse.of` with a constant of `cross.problem.ActionProblem`
   - a change that happens outside an Action (a CDI event of the Handler): a `<X>EventReceiver` that broadcasts it, like `ReservationEventReceiver`
7. **Texts.** Each text of the page as a code `<x>.<component>.<element>` in `src/main/messages/en.json`, the title and a Business rule's problem type (the full URI) included, and in every other language file there. Plurals and numbers inside a sentence belong in the message (MessageFormat 2).
8. **Generate.** Run `./mvnw -q -pl inbound-http-json-vm -am process-classes`. It writes the VM types, the `<X>ActionReceiverClient`, the Page table and the Message codes into `cross/htmlrender/generated/types/`. Expect `tsc` errors here until step 10 is done.
9. **Templates.** One `<x>-<component>.ts` per route next to the VMs, each exporting `<RouteName> = (vm: <RouteName>VM): HtmlResult => html\`…\``. Templates follow these rules:
   - Component URLs come from `nameUrl` / `nameIdUrl`, event names from `eventName`, mutation URLs from the API client (`hx-post="${<x>Api.save()}"`). A string literal URL slips past the type check.
   - Texts come from `t("<code>", {…})`, a bare number or date from `formatNumber` / `formatDate`. A status picks one code per value, each written out.
   - A component that shows changed data re-fetches itself, and catches up when the push channel opens:
     ```html
     <div id="<x>-list" hx-get="${nameUrl("<X>List")}"
          hx-trigger="${eventName("<X>Saved")} from:body, ${eventName("ChannelOpened")} from:body"
          hx-swap="outerMorph" hx-sync="this:queue last">
     ```
   - A form sits in a wrapper of its own route, which comes back empty after its own submit. Its event bubbles up from the form, so there is no `from:body`, which would let another page's submit clear it, and no `ChannelOpened`:
     ```html
     <div class="box" hx-get="${nameUrl("<X>Form")}" hx-trigger="${eventName("<X>Saved")}"
          hx-swap="outerHTML" hx-sync="this:queue last">
       <form hx-post="${<x>Api.save()}" hx-swap="none">
         … <input id="<x>-name" class="input" name="name" ${attrs(vm.constraints.name)}> …
         <p class="help is-danger" data-form-problems></p>
         <button type="submit" class="button is-primary">${t("<x>.form.submit")}</button>
     ```
     With validation: `${attrs(vm.constraints.name, vm.messages.name)}`. No `type`, `required`, `min` or `maxlength` by hand, no error markup, no `hx-status`: the `form-problems` extension shows the problem details at the fields.
   - A form or a self-loading part inside a component that re-fetches goes into a block with `hx-morph-skip-children` and an `id` that names its record, as in `occupied-tables.ts`.
   - A part of another feature slice loads itself, by its route name: `<div hx-get="${nameUrl("<Y>List")}" hx-trigger="load" hx-swap="outerHTML"></div>`. Never import from that slice, nor from `routes.ts`: `HtmxHonoConventionsTest` fails (since 2.3).
   - A link to a page is `<a href="<Page URL>">`. Never `hx-get` a page into `#app`, and never `hx-push-url` a component route.
   - Markup uses Bulma's classes, as the reservation form does: `field`/`control`/`label`/`input`, `button`.
10. **Wire.**
    - `<x>-routes.ts`, next to the templates: `export const <x>Routes = {…} satisfies Partial<Record<UiRouteName, RouteDefinition>>`, with one `<RouteName>: {url: () => nameUrl("<RouteName>"), render: <RouteName>}` entry per route; for one entity, `url: (id: number) => nameIdUrl("<RouteName>", id)`.
    - `routes.ts`, in the root package: for a new feature, its import and `...<x>Routes`.
    - In a project from tta before 2.3 there is no `<x>-routes.ts`: the entries go straight into `cross/htmlrender/app/routes.ts`.
    - `api.ts`, in `cross.htmlrender.app`: `export const <x>Api = new <X>ActionReceiverClient(urlOnly);`
    - The page needs nothing more: `pages.ts`, the Menu and the shell follow from `UiPage`. Don't touch the shell.
11. **Test.** `<X>UiTest` in `app-server`, shaped like `ReservationUiTest`, asserts:
    - each route answers its envelope (`route` and the VM's fields), a form's route its Field constraints
    - each action answers 204 with its event (or the redirect)
    - each invalid input answers 400, `application/problem+json`, with a pointer and a detail per field; a Business rule its 409

    `PagesTest` covers the new Page URL by itself. That an event is pushed is tested as in `ReservationPushTest`. A view model that calculates something (totals, percentages, grouping) gets a plain JUnit test next to it in `inbound-http-json-vm`. Receivers are tested only through `<X>UiTest`.
12. **Verify.** Run `./mvnw verify`. Done when it is green, including `ArchitectureTest`, `HtmxHonoConventionsTest`, `tsc` and `<X>UiTest`, and the build warns of no missing translation for the new codes. Report the page and its URL, the routes, the actions with their answers, the events, the texts per language and the test. Browser tests belong to the playwright skill.
