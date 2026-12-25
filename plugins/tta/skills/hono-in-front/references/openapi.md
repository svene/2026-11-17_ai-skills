# Hono in front with OpenAPI

For a project with `openapi=true` and `ui=hono-in-front`. The wire stays the same; the hand-written spec `inbound-http-json-vm/src/main/openapi/inbound-http-json-vm.yaml` replaces Java as the source of the names and types ([HTTP JSON view models with OpenAPI: With hono-in-front](https://github.com/svene/2026-12-06_tta/blob/main/docs/technologies/http-json-vm/openapi.md#with-hono-in-front)). What replaces what is in the table of the htmx-hono skill's [openapi.md](../../htmx-hono/references/openapi.md), except for the pages:

- The Front server answers the Page URLs, so they are not in the spec, except in the `HX-Redirect` enum of an Action that goes there. There is no tag `Pages` and no `PageReceiver`.
- The generated Contract of an Action has `@Produces("application/problem+json")`. That is right here: `ui-hono/browser/error-rules.ts` adds this type to the `Accept` of every Action.
- The Page table is written by hand in `inbound-http-json-vm`, `cross/htmlrender/app/pages.ts`: `satisfies Record<string, PageEntry> & Record<RedirectTarget, PageEntry>`. `ui-hono/src/pages.ts` only turns it into a list.

## A new page

[add-page.md](add-page.md), with the changes of the htmx-hono skill's [A new page](../../htmx-hono/references/openapi.md#a-new-page) for its steps 3 to 11, without the parts on the tag `Pages`, `app.PageReceiver`, `DEFAULT_PAGE` and `PagesTest`. The page itself is one entry in `pages.ts`, `"/<x>": {title: "<x>.page.title", routes: [{name: "<X>Page"}]}`: first only for a new Default page. A link to it is `<a href="${pageUrl("/<x>")}">`.

## The checklist

These rows of the table in step 4 of [SKILL.md](../SKILL.md) read differently. Their numbers, the output and the other rows stay.

| # | Check | Severity | Build |
|---|---|---|---|
| 1 | `pages` in `app/pages.ts` lacks `satisfies Record<string, PageEntry> & Record<RedirectTarget, PageEntry>`, or `routes` in `routes.ts` (in the root package; before tta 2.3 in `cross.htmlrender.app`) lacks `satisfies Record<UiRouteName, RouteDefinition>`, with the types from `infra/spec.ts` | major | yes |
| 2 | a hand-written TypeScript type for a view model, instead of `VmOf<…>` or a schema from `api.d.ts` | major | part: a type named `*VM`; by hand: a view-model type with another name |
| 3 | a literal URL in a mutation attribute instead of an `action.<verb>(…)` call | major | yes |
| 4 | an `hx-<verb>` attribute whose helper is `action.<other verb>` | major | yes |
| 5 | an `*ActionReceiver` that implements no Contract, or has `@Produces` of its own; or `browser/error-rules.ts` no longer adds `application/problem+json` to an Action's `Accept`: the Contract produces only that, and htmx's `text/html` alone gets a `406` | major | — |
| 6 | a literal URL in `hx-get`, or a literal event name in `hx-trigger`, instead of `nameUrl` and `eventName` from `infra/spec.ts` | minor | yes |
| 14 | as in SKILL.md, with `app/pages.ts` as the Page table | major | part, as in SKILL.md |
