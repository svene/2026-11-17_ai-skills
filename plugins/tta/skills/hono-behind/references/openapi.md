# Hono behind with OpenAPI

For a project with `openapi=true` and `ui=hono-behind`. The wire of the component routes and Actions stays the same; the hand-written spec `inbound-http-json-vm/src/main/openapi/inbound-http-json-vm.yaml` replaces Java as the source of the names and types ([HTTP JSON view models with OpenAPI: With hono-behind](https://github.com/svene/2026-12-06_tta/blob/main/docs/technologies/http-json-vm/openapi.md#with-hono-behind)). What replaces what is in the table of the htmx-hono skill's [openapi.md](../../htmx-hono/references/openapi.md), except for the pages:

| Without OpenAPI | With OpenAPI |
|---|---|
| `UiPageReceiver` answers every Page URL, through the internal `/uipage/<name>` | a path per Page URL in the spec, whose `200` is the page's own page envelope, and a method on the feature's `<X>UiReceiver`; there is no `/uipage/`, no tag `Pages` and no `PageReceiver` |
| `UiPage`: path, title, routes | `app/pages.ts`, written by hand: path and title, in the Menu's order, `satisfies {[N in PageName]: PageEntry<N>} & Record<Exclude<RedirectTarget, PagePath>, never>`. `ui-hono/src/pages.ts` only turns it into a list |
| the filter reads `UiPage` | the filter reads `UiPageUrls.ALL`, the Page URLs once more in Java, the default page first. `PageUrlsTest` compares it with the spec, and its first entry with the first of `pages.ts` |

- The spec documents the JSON only, not the HTML of the same URLs.
- The generated Contract of an Action has `@Produces("application/problem+json")`. That is right here: `ui-hono/browser/error-rules.ts` adds this type to the `Accept` of every Action.

## A new page

[add-page.md](add-page.md), with the changes of the htmx-hono skill's [A new page](../../htmx-hono/references/openapi.md#a-new-page) for its steps 3 to 11, without the parts on the tag `Pages`, `app.PageReceiver`, `DEFAULT_PAGE` and `PagesTest`. The page itself:

- **in the spec**: a path `/<x>` with tag `<X>Ui`, `operationId: <x>UiPage`, whose `200` is a schema `<X>UiPage` with `page: {const: <X>}` and `parts`, a `prefixItems` tuple of the Envelopes with `items: false` and `minItems`, as `KitchenUiPage` has it;
- **in Java**: a record `<X>UiPage` after `KitchenUiPage`, `@RegisterForReflection`, whose constructor takes the typed Envelopes; its entry in the pom's `schemaMappings`; the method on `<X>UiReceiver`, `return Response.ok(new <X>UiPage(…)).build()`; its URL in `UiPageUrls.ALL`. Without the last, the filter does not know the page: a browser gets its JSON and htmx a `406`; `PageUrlsTest` fails;
- **in `pages.ts`**: `<X>: {path: "/<x>", title: "<x>.page.title"}`, at its place in the Menu. For a new default page, first here and in `UiPageUrls.ALL`.

A link to it is `<a href="${pageUrl("/<x>")}">`.

**A page holds parts of its own slice only.** A part of another slice loads itself from the template, by its route name; a page that belongs to no feature gets a slice of its own.

`PageEnvelopeTest` opens every URL of `UiPageUrls`, so the new page needs no test of its own for the Contract test's coverage.

## The checklist

These rows of the table in step 4 of [SKILL.md](../SKILL.md) read differently. Their numbers, the output and the other rows stay.

| # | Check | Severity | Build |
|---|---|---|---|
| 1 | `pages` in `app/pages.ts` lacks `satisfies {[N in PageName]: PageEntry<N>} & Record<Exclude<RedirectTarget, PagePath>, never>`, or `routes` in `routes.ts` (in the root package; before tta 2.3 in `cross.htmlrender.app`) lacks `satisfies Record<UiRouteName, RouteDefinition>`, with the types from `infra/spec.ts` | major | yes |
| 2 | a hand-written TypeScript type for a view model, instead of `VmOf<…>` or a schema from `api.d.ts` | major | part: a type named `*VM`; by hand: a view-model type with another name |
| 3 | a literal URL in a mutation attribute instead of an `action.<verb>(…)` call | major | yes |
| 4 | an `hx-<verb>` attribute whose helper is `action.<other verb>` | major | yes |
| 5 | an `*ActionReceiver` that implements no Contract, or has `@Produces` of its own; or `browser/error-rules.ts` no longer adds `application/problem+json` to an Action's `Accept`: the Contract produces only that, and htmx's `text/html` alone gets a `406` | major | — |
| 6 | a literal URL in `hx-get`, or a literal event name in `hx-trigger`, instead of `nameUrl` and `eventName` from `infra/spec.ts` | minor | yes |
| 12 | as in SKILL.md, with `app/pages.ts` as the Page table; also a page of the spec missing in `UiPageUrls`, or the reverse | major | part, as in SKILL.md, and `PageUrlsTest`; by hand: the rest |
| 13 | as in SKILL.md, without `/uipage/…`; also a page's method that answers parts of another slice | major | part, as in SKILL.md, and `ArchitectureTest` for the other slice |
