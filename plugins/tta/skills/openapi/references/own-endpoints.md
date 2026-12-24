# Putting an endpoint into the spec

For an endpoint of the user's own that exists already, when the Technique is added or when the conformance check finds it missing. For a new feature, start from the triptych skill's [openapi-feature.md](../../triptych/references/openapi-feature.md), which writes the spec first; the pom and the tests are the same. The wire must not change: the spec describes what the endpoint does today. If that breaks one of tta's rules (a `400` that is not problem details, say), report it and ask before changing it.

## JSON API

In `inbound-http-jsonapi`, with the `reservation` entries as the pattern:

1. **Spec.** Add to `src/main/openapi/inbound-http-jsonapi.yaml`:
   - the feature's tag, `<X>`, and one path per URL. The `operationId` is the Receiver method's name, so the method keeps it.
   - every response the method can give. Read its returns, its `@ServerExceptionMapper`s and what the Handler throws: `400` as `#/components/responses/InvalidInput` if it reads a body, `404` as `#/components/responses/NotFound` (its description names tta's resources: extend it), and for a Business rule's `409` a response and a `<Rule>Problem` schema like `TableNotOccupiedProblem`.
   - one schema per record, with the record's name and its components. `required`: in a request, what the endpoint rejects when it is missing; in a response, what is always there, and every primitive component.
   - the constraints the endpoint checks today, no more: not blank is `minLength: 1` with `pattern: '\S'`, at most 20 is `maximum: 20`, "contains an @" is `pattern: '@'` and not `format: email`, which is stricter.
   - an `example` of a valid request in each request schema, and one on each path parameter.
2. **Records.** Each is a top-level record in the feature slice, `@RegisterForReflection`. A record nested in the Receiver moves to a file of its own; nested, its schema would need the joined name (`CustomerReceiverCustomerJson`), which callers would see.
   - A request record's components are `String` for a number or boolean. If the user's record has `int age`, either make it `String` and parse it (with the validation Technique, through the Domain value's text form), or keep the behaviour: `Integer age` in the record and `format: typed` in the spec. Prefer the second while adding the Technique, and report it.
   - A response record is typed as the schema says: `int64` is `long`, `format: uri` is `URI`, a date or time is a `String`.
   - A record that is not on the wire goes into `NOT_WIRE_TYPES` of `WireTypeStructureTest`.
3. **Pom.** One execution `contracts-<x>` for the feature, and a `schemaMappings` entry for each schema an operation names directly ([the fragment](../../triptych/references/openapi-feature.md)).
4. **Receiver.** `implements <X>Contract`, `@Override` on each method. Remove `@Path`, the verbs, `@Consumes`, `@Produces` and the parameter annotations, and their imports. Keep `@RunOnVirtualThread`, security annotations and the exception mappers. Each method returns `Response`: wrap a plain return value in `Response.ok(…).build()`. A path parameter with `format: int32` or `int64` is an `Integer` or `Long`, without a format a `String`.
5. **Tests.** Each documented response needs a `@QuarkusTest` that produces it through RestAssured. Tests with a `@TestProfile` run in an instance of their own and do not count, nor does another HTTP client. Mark the methods that send what the spec forbids `@InvalidInput`. Never remove a response from the spec because no test produces it: write the test.

| The build says | It means |
|---|---|
| cannot find symbol `<X>Contract` | no execution names the tag, or it is misspelled there: the generator does not report either |
| package `org.openapitools.model` does not exist | a schema an operation names has no `schemaMappings` entry |
| records without a schema of the same name | a Wire type is missing in the spec, or is nested |
| documented in `<module>.yaml`, but no test produced them | a response without a test (step 5) |
| exchanges no spec documents | an endpoint or status is missing in the spec |
| does not conform …, `validation.request…` | the test sends invalid input (`@InvalidInput`), or the spec is stricter than the endpoint |
| does not conform …, `validation.response…` | the answer and its schema differ: correct the spec if the endpoint is right |

## View-model routes, Actions and pages

In `inbound-http-json-vm`, for a component, form or page of the user's own. The general rules above hold, with the tags `<X>Ui` (routes) and `<X>Action` (Actions) in one execution. What replaces what is defined in [HTTP JSON view models with OpenAPI](https://github.com/svene/2026-12-06_tta/blob/main/docs/technologies/http-json-vm/openapi.md); the pattern is the `reservation` slice in `target/tta/render`.

- **Route:** a path `/uiroute/<Route>` with its query parameters (an id is `{type: integer, format: typed}`), and a schema `<Route>Envelope` whose `route` is `{const: <Route>}`. In Java a record `<Route>Envelope(route, vm)` next to the VM, and a method on `<X>UiReceiver implements <X>UiContract`, in place of the entry in its `UiRouteSource`.
- **View models:** a schema for each record, nested ones too, with their joined names as in the generated spec.
- **Action:** its form fields with an `example`, the `204` with a required `HX-Trigger` header whose `enum` is the event, or `HX-Redirect` with an `enum` of Page URLs, and its errors.
- **Event:** in an `HX-Trigger` enum, or in `UiPushEvent` if it only comes over the push channel. Its constant stays in `UiEventName`; `WireTypeStructureTest` compares them.
- **Page and templates**, by UI:

  | UI | A page | In a template |
  |---|---|---|
  | `htmx-hono` | a path with tag `Pages`, its method in `app.PageReceiver`, its entry in `pages.ts` | the helpers of `infra/spec.ts` instead of `api.ts`: see the htmx-hono skill's [openapi.md](../../htmx-hono/references/openapi.md) |
  | `hono-in-front` | its entry in `pages.ts`; not in the spec, except in the `HX-Redirect` enum of an Action that goes there | the helpers of `infra/spec.ts` instead of `api.ts` |
  | `hono-behind` | a path in the spec with a page envelope, a record `<X>UiPage`, a method on the feature's `*UiReceiver`, its URL in `UiPageUrls`, its entry in `pages.ts` | the helpers of `infra/spec.ts` instead of `api.ts`: see the hono-behind skill's [openapi.md](../../hono-behind/references/openapi.md) |
  | `jablona` | a path in the spec with a page envelope, a record `<X>UiPage`, a method on the feature's `*UiReceiver`, its constant in `UiPage` | `UiRouteName.<Route>.url()`, `actionUrl(…)` of the Contract; each `<Route>Envelope` names its template in `render()`. `UiRouteName` stays, without its `Catalog`: see the jablona skill's [openapi.md](../../jablona/references/openapi.md) |

  With `hono-behind` and `jablona`, a page's envelope holds only parts of its own slice; a part of another slice loads itself from the template.
