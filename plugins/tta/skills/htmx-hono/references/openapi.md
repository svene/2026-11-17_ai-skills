# htmx + Hono with OpenAPI

For a project with `openapi=true` and `ui=htmx-hono`. The wire stays the same; the hand-written spec `inbound-http-json-vm/src/main/openapi/inbound-http-json-vm.yaml` replaces Java as the source of the names and types ([HTTP JSON view models with OpenAPI](https://github.com/svene/2026-12-06_tta/blob/main/docs/technologies/http-json-vm/openapi.md)).

| Without OpenAPI | With OpenAPI |
|---|---|
| `UiRouteName`, `UiRouteSource`, `UiRouteReceiver`, `UiResponse` | a path `/uiroute/<Route>` per route in the spec; `<X>UiReceiver implements <X>UiContract`; one record `<Route>Envelope(route, vm)` per route |
| `@Path`, verbs and `@FormParam` on the `*ActionReceiver` | `implements <X>ActionContract`, no annotations of its own |
| `UiPage`, `infra.PageReceiver` | a path per Page URL in the spec (tag `Pages`); `app.PageReceiver implements PagesContract`; `pages.ts` written by hand |
| `UiEventName` as the source | the `HX-Trigger` enums and `UiPushEvent` in the spec; the enum stays as Java constants, which `WireTypeStructureTest` compares with them |
| `api.ts`, `<x>Api.save()`, `nameIdUrl(route, id)`, `XxxVM` types | `infra/spec.ts`: `action.post("/<x>")`, `nameUrl(route, {id})`, `VmOf<"<Route>">`, `field(verb, path, name)`; `pageUrl(path)` from `pages.ts` |
| typescript-generator | openapi-typescript writes `generated/types/api.d.ts` (`npm run generate`) |

## A new page

[add-page.md](add-page.md) with these changes. The spec comes first; the module's pom needs a generator execution for a new feature: the triptych skill's [openapi-feature.md](../../triptych/references/openapi-feature.md).

- **Step 3, names**, in the spec instead of the enums:
  - each route: a path `/uiroute/<Route>` with tag `<X>Ui`, its query parameters, and a schema `<Route>Envelope` whose `route` is `{const: <Route>}`;
  - each Action: a path with tag `<X>Action`, its form fields with an `example`, `204` with a required `HX-Trigger` header whose `enum` names the event (or `HX-Redirect` with an `enum` of Page URLs), `400` as `#/components/responses/InvalidInput`, and `409` for a Business rule. A required text has `minLength: 1` and `pattern: '\S'`;
  - an event that comes only from the push channel: in `UiPushEvent`. Every event also as a constant of `UiEventName`;
  - the page: a path with tag `Pages`, whose `GET` answers `200` with `text/html`.
- **Step 5, reads**: `<X>UiReceiver implements <X>UiContract`, `@RunOnVirtualThread`, one method per route that returns `Response.ok(new <Route>Envelope(vm)).build()`. Each `<Route>Envelope` is a record next to its VM, with a constructor that sets `route`, and an entry in the pom's `schemaMappings`.
- **Step 6, writes**: `<X>ActionReceiver implements <X>ActionContract`, without `@Path`, verb or media types.
- **Page**: its method in `app.PageReceiver` (`return shell();`) and its entry in `pages.ts`, `"/<x>": {title: "<x>.page.title", routes: [{name: "<X>Page"}]}`. The type check fails without the entry, the compiler without the method. For a new default page, make its entry the first and change `DEFAULT_PAGE` in `PageReceiver`; `PagesTest` compares them.
- **Step 8, generate**: types and Contracts are generated in `generate-sources`, before Java compiles, so the type check fails first. Finish the browser side, then build.
- **Step 9, templates**: `VmOf<"<Route>">` for the VM, `hx-post="${action.post("/<x>")}"`, `name="${field("post", "/<x>", "name")}"`, `nameUrl("<Route>", {id})`, `<a href="${pageUrl("/<x>")}">`. The attribute's verb and the helper's must agree.
- **Step 10, wire**: the slice's `<x>-routes.ts` and `routes.ts` only; there is no `api.ts`. The route table ends in `satisfies {[R in UiRouteName]?: RouteDefinition & {render: (vm: VmOf<R>) => unknown}}`, which checks each template against its view model; a route of one entity has `url: (id: number) => nameUrl("<RouteName>", {id})`.
- **Step 11, test**: every documented response needs a test that produces it, or `ContractCoverageTest` fails; a test that sends what the spec forbids is `@InvalidInput`.

## The checklist

These rows of the table in step 4 of [SKILL.md](../SKILL.md) read differently ([What enforces them](https://github.com/svene/2026-12-06_tta/blob/main/docs/technologies/http-json-vm/openapi.md#what-enforces-them)). Their numbers, the output and the other rows stay.

| # | Check | Severity | Build |
|---|---|---|---|
| 1 | `routes` in `routes.ts` (in the root package; before tta 2.3 in `cross.htmlrender.app`) lacks `satisfies Record<UiRouteName, RouteDefinition>`, with `UiRouteName` from `infra/spec.ts` | major | yes |
| 2 | a hand-written TypeScript type for a view model, instead of `VmOf<…>` or a schema from `api.d.ts` | major | part: a type named `*VM`; by hand: a view-model type with another name |
| 3 | a literal URL in a mutation attribute instead of an `action.<verb>(…)` call | major | yes |
| 4 | an `hx-<verb>` attribute whose helper is `action.<other verb>` | major | yes |
| 5 | holds by construction: the Contract's methods return `Response`. A finding only for an `*ActionReceiver` that implements no Contract | major | — |
| 7 | a literal URL in `hx-get`, or a literal event name in `hx-trigger`, instead of `nameUrl` and `eventName` from `infra/spec.ts` | minor | yes |
| 16 | the TypeScript types generated by anything but openapi-typescript from the committed spec | minor | — |
| 18 | as in SKILL.md, with `pages.ts` as the Page table: `satisfies Record<PagePath, PageEntry> & Record<Exclude<RedirectTarget, PagePath>, never>` | major | part, as in SKILL.md |
