# Jablona with OpenAPI

For a project with `openapi=true` and `ui=jablona`. The wire of the component routes and Actions stays the same; the hand-written spec `inbound-http-json-vm/src/main/openapi/inbound-http-json-vm.yaml` becomes the source of the names and paths ([Jablona with Quarkus: With OpenAPI](https://github.com/svene/2026-12-06_tta/blob/main/docs/techniques/jablona/quarkus.md#with-openapi)). No TypeScript is generated from it.

| Without OpenAPI | With OpenAPI |
|---|---|
| `UiRouteSource` with a `UiComponent` per route | `<X>UiReceiver implements <X>UiContract`, a method per route that answers a record `<Route>Envelope(route, vm)`, which `implements UiEnvelope` and names its template in `render()` |
| `UiPageReceiver` answers every Page URL | a path per Page URL in the spec, a method on the feature's `<X>UiReceiver`, a record `<X>UiPage implements UiPageEnvelope` |
| `UiPage`: path, title, routes | `UiPage`: path and title; `UiPageTest` compares it with the spec, and every `HX-Redirect` target with it |
| `UiRouteName` is the source of the routes | the spec is; the enum stays, because a template may load a part of another slice, whose Contract it must not name. `UiRouteNameTest` compares the two, and the `.url()` or `.url(id)` of each template with the route's parameters |
| `UiEventName` is the source of the events | the `HX-Trigger` enums and `UiPushEvent` in the spec; `WireTypeStructureTest` compares the constants |
| `@Path`, verbs and `@FormParam` on the `*ActionReceiver` | on the generated `<X>ActionContract`: `actionUrl(<X>ActionContract.class, "<method>", …)`. The Receiver has none of them, so naming it instead fails `JablonaConventionsTest` |

The Contract of an Action has `@Produces("application/problem+json")`. That is right here: `assets/js/error-rules.js` adds this type to the `Accept` of every Action.

## A new page

[add-page.md](add-page.md) with these changes. The spec comes first; the module's pom needs a generator execution for a new feature: the triptych skill's [openapi-feature.md](../../triptych/references/openapi-feature.md).

- **Names**, in the spec and in the enums:
  - routes, Actions and events as in the htmx-hono skill's [A new page](../../htmx-hono/references/openapi.md#a-new-page), step 3, each route also as a constant of `UiRouteName`;
  - the page: a path `/<x>` with tag `<X>Ui` (there is no tag `Pages`), `operationId: <x>UiPage`, whose `200` is a schema `<X>UiPage` with `page` as a `const` and `parts`, as `KitchenUiPage` has it; and the constant `<X>("/<x>", Msg::<x>PageTitle)` in `UiPage`, first only for a new default page.
- **Reads**: `<X>UiReceiver implements <X>UiContract`, `@RunOnVirtualThread`, one method per route and page, each returning `Response.ok(new …Envelope(vm)).build()` or `…UiPage`. Shape the two records after `KitchenPageEnvelope` and `KitchenUiPage`, `@RegisterForReflection`, with an entry each in the pom's `schemaMappings`.
- **A page holds parts of its own slice only.** A part of another slice loads itself from the template, by `UiRouteName`.
- **Writes**: `<X>ActionReceiver implements <X>ActionContract`, without `@Path`, verb or media types, but with `@RegisterForReflection(targets = <X>ActionContract.class)`: `actionUrl` reads the Contract's `@Path`s by reflection, which a native image allows only for registered classes. `JablonaConventionsTest` checks it.
- **Test**: every documented response needs a test that produces it, or `ContractCoverageTest` fails; a test that sends what the spec forbids is `@InvalidInput`.

## The checklist

These rows of the table in step 4 of [SKILL.md](../SKILL.md) read differently. Their numbers, the output and the other rows stay.

| # | Check | Severity | Build |
|---|---|---|---|
| 1 | an `*Envelope` that does not implement `UiEnvelope`, or a `*UiPage` that does not implement `UiPageEnvelope`; a `render()` that casts, or does more than call the route's template | major | part: the interfaces; by hand: `render()` |
| 4 | a mutation attribute without `actionUrl(<X>ActionContract.class, …)`, or naming a method that does not exist or has another verb; an `*ActionReceiver` without `@RegisterForReflection(targets = <X>ActionContract.class)`: in a native image its forms do not work | major | yes; before tta 2.4.1 neither the annotation nor its test is generated, so check it by hand |
| 5 | a form whose fields are not exactly the `@FormParam`s of its Action's Contract | major | yes |
| 6 | an `*ActionReceiver` that implements no Contract, or has `@Produces` of its own; or `error-rules.js` no longer adds `application/problem+json` to an Action's `Accept`: the Contract produces only that, and htmx's `text/html` alone gets a `406` | major | — |
| 12 | as in SKILL.md; also a page of `UiPage` that is not in the spec, or the reverse, and an `HX-Redirect` target that is no page | major | part, as in SKILL.md, and `UiPageTest`; by hand: the rest |
