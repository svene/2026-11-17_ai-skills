# Boundary: HTTP JSON API (`inbound-http-jsonapi`)

The caller is synchronous, so the invalid branch answers it: **400** with every violation, as
[problem details](https://github.com/svene/2026-12-06_tta/blob/main/docs/technologies/http-jsonapi/README.md#errors-are-problem-details)
(RFC 9457, [ADR 0003](https://github.com/svene/2026-12-06_tta/blob/main/docs/adr/0003-http-errors-are-problem-details.md)).
tta's `ReservationReceiver` is the pattern.

Problem details are not validation's: every tta project has them. With Hand-written validation it has the same
`ProblemResponse` and `FieldViolation` (from the libraries `tta-http` and `tta-validation`), the unreadable-body
mappers below and the global mappers; the Receiver then builds each `FieldViolation` itself. With this Technique
`FieldViolation.of(violations)` maps the `ConstraintViolation`s, and each entry gains its Message code.
`ArchitectureTest` (not `ValidationArchitectureTest`) checks the Receivers' errors, so the triptych skill's
conformance check covers them.

With `openapi=true` the Receiver implements a generated Contract instead of declaring paths and verbs, and the Wire
type is a schema of the spec: see the triptych skill's
[openapi-feature.md](../../../triptych/references/openapi-feature.md). What follows is the same in both cases.

## The body

Content type `application/problem+json`, the type `<base>/invalid-input` (base from `problem.base-uri`), one
`errors` entry per violation, sorted by pointer, then detail:

```json
{
  "type": "https://example.org/problems/invalid-input",
  "title": "Invalid input",
  "status": 400,
  "errors": [{ "detail": "must be greater than or equal to 1", "pointer": "#/persons",
               "code": "jakarta.validation.constraints.Min.message", "params": { "value": 1 } }]
}
```

- **`detail`** is the violation's message, **`pointer`** a JSON Pointer to the offending value in the request
  body, made from the violation's path: `#/persons`, `#/items/1/quantity` for an item of a list, `#` for the whole
  body. Hibernate Validator reports a constructor parameter as `Reservation.persons`, so the pointer is `#/persons`.
  This works when the Wire type's field names match the record's components; when they differ, rename the fields of
  the mapped violations in that Receiver.
- **`code`** and **`params`** are the [Message code](https://github.com/svene/2026-12-06_tta/blob/main/docs/techniques/validation/README.md#message-codes): the
  constraint's message key and its attributes, for a client that shows messages in its user's language. `detail` stays
  English, and the server never translates. A constraint whose message is written out has no key, so its entry has no
  code: use a key. A violation a boundary finds itself (`must not be empty`, `must be valid JSON`) has none either.
- No `detail` at the top level and no `instance`: the type, `title` and `errors` say it all.
- A Business rule is not validation: its `409` is problem details too, with its own constant of the module's
  enum `cross.problem.JsonApiProblem`, which implements `ProblemType`, and its data in extension members
  (`ProblemResponse.of(LOG, "TABLE_NOT_OCCUPIED", JsonApiProblem.TABLE_NOT_OCCUPIED, Map.of("table", number))`).
- **The global mappers** answer every other 4xx and 5xx as problem details. There are two, once per application,
  in `app-server`'s `cross.problem.GlobalProblemMappers`: one for every `WebApplicationException` (404, 405, 406, 415, … with its own status) and
  one for any other `Throwable` as 500 (logged; the exception never goes into the body). The body comes from
  `ProblemResponse.aboutBlank(status)`. They answer problem details only to a JSON caller: one whose `Accept` names
  `application/json` or `application/problem+json`. A wildcard (`*/*`, `application/*`) does not count. Any other
  caller gets `e.getResponse()` unchanged, so browsers and curl get the server's default error response, and a
  module that serves HTML keeps its own error pages. A 405 never reaches a
  resource-local mapper: JAX-RS decides it before it matches the class.
- An older project keeps its own version's classes until it is migrated: before tta 1.11 `ProblemResponse` and
  `FieldViolation` in its own `cross` slices, before tta 0.9 a body `[{"field", "message"}]` from `ViolationJson` and
  `BadRequest`. Don't mix two shapes in one module.

## The Wire type

The **Wire type** is the request record the Receiver reads into (`ReservationRequest`, `@RegisterForReflection`). It stays bare: no constraint
annotations and no `@Valid` ([RVALID-ON-WIRE-TYPE](https://github.com/svene/2026-12-06_tta/blob/main/docs/techniques/validation/README.md#rejected-alternatives)), and Jackson deserializes into it, never into the domain
value ([RDESERIALIZE-INTO-DOMAIN](https://github.com/svene/2026-12-06_tta/blob/main/docs/techniques/validation/README.md#rejected-alternatives)). The contract stays typed either way: a caller who follows it sends `2` for
`persons` and cannot tell which of the two Wire types the Receiver reads into
([Typed or text wire type](https://github.com/svene/2026-12-06_tta/blob/main/docs/techniques/validation/README.md#typed-or-text-wire-type)).

- **Text wire type (use this; tta generates it).** Every value field is `String`
  (`ReservationRequest(String name, String persons)`), and the Receiver calls the domain's text overload
  `parse(String, String)`. A missing field is `must not be blank`, `"abc"`, `5.7` or `true` is `must be a number`,
  each with its pointer and together with the domain violations, in one 400. The Receiver has one layer of checks
  (the domain), and the text overload is needed for forms anyway.
- **Typed wire type (the alternative you will meet; the supermarket demo uses it).** Fields have the contract's types
  (`Integer persons`). Then the Receiver needs three layers: a strict reader for this resource
  (`@CustomDeserialization(StrictJsonReader.class)`, or Jackson accepts `"5"` and truncates `5.7`), a structure check
  for missing fields (boxed types, so a missing field stays `null`), then the typed `parse()`. A wrong type stops the
  request before any other check. Its only gain: a spec generated from the code shows the contract's types without
  help. Keep an existing Typed wire type when the user wants it; don't introduce one.

With a Text wire type, a spec generated from the code shows text: each field states its contract type once
(e.g. `@Schema(type = INTEGER)`).

## The shape

- **A null body** (an empty request) is answered before `parse()`, with the pointer `#`:
  `ProblemResponse.invalidInput(LOG, "<OP>_INVALID", List.of(new FieldViolation(List.of(), "must not be empty")))`.
  A missing field arrives as `null` and is reported by the domain's `@NotBlank` (on the text constructor).
- **The method** logs `<OP>_RECEIVED`, then switches exhaustively over `<Value>.parse(…)`: the value goes to the
  Handler, whose result is the answer (201, or 202 when it is decided later, as in tta's `reservation`);
  `Parsed<Value>.Invalid` answers
  `ProblemResponse.invalidInput(LOG, "<OP>_INVALID", FieldViolation.of(invalid.violations()))`.
- **The mapping is shared, not per Receiver.** `tta-http` holds `ProblemDetail` (the body), `ProblemType` (the interface
  the project's enum of Business-rule problems implements) and `ProblemResponse`. `ProblemResponse.invalidInput` turns
  `FieldViolation`s into
  `errors` entries, logs `<OP>_INVALID` at WARN on the Receiver's own logger and builds the 400. The Receiver
  passes its logger and its event name, so the log keeps the Receiver's category and `<OP>_INVALID` stays visible
  in the Receiver. Never build the body or the 400 in a Receiver.

No exception mapper is involved in validation: the 400 is built in the method from the switch.

## A body that cannot be read

Invalid JSON, and an object or array where a single value belongs, fail in Jackson before the method runs, with
either Wire type (with a Typed wire type, a value of the wrong JSON type too). Without a mapper the client gets
Quarkus's own body, or an empty 400: not problem details. So **every Receiver class that has a method with a JSON
body declares two `@ServerExceptionMapper` methods, inside the class**, with or without validation (outside it, or in a base class, Quarkus
applies them to every resource, including the HTML and view-model modules). Both delegate to the shared
`cross.jsonapi.JsonInputErrors`, which makes `FieldViolation`s from the exception's JSON path, and answer through
the same `ProblemResponse.invalidInput` as the invalid branch:

```java
@ServerExceptionMapper
public Response mapMismatchedInput(MismatchedInputException e) {
    return ProblemResponse.invalidInput(LOG, "JSON_UNREADABLE", JsonInputErrors.of(e));
}

@ServerExceptionMapper
public Response mapWebApplicationException(WebApplicationException e) {
    return JsonInputErrors.of(e)
            .map(violations -> ProblemResponse.invalidInput(LOG, "JSON_UNREADABLE", violations))
            .orElseGet(() -> ProblemResponse.aboutBlank(e.getResponse().getStatusInfo()));
}
```

- `errors` entries: `{"detail": "must be valid JSON", "pointer": "#"}`, `{"detail": "must be a single value",
  "pointer": "#/persons"}`, and pointer `#` for a top-level array. With the Text wire type the message speaks of the
  contract, not the Java type.
- The event is `JSON_UNREADABLE` at WARN, with no `<OP>_RECEIVED` before it: the method never ran.
- The second mapper unwraps the `WebApplicationException` Quarkus throws for JSON it can't tokenize. Any other
  `WebApplicationException` the class throws (a `NotFoundException`) is answered by `ProblemResponse.aboutBlank(status)`,
  the code the global mappers use too, so it is problem details: `e.getResponse()` would give an empty body. Unlike
  the global mappers it doesn't check `Accept`: every error the JSON API answers is problem details. It must never
  return `null`, which Quarkus answers with 204. Over HTTP this fallback is rarely reached: an unknown path (404)
  or a 415 goes to the global mappers.
- An empty body and a JSON `null` don't fail in Jackson: they reach the method as `null` (see the null body above).
- These mappers handle deserialization, which is not validation. Detail:
  [Both: a body that cannot be read](https://github.com/svene/2026-12-06_tta/blob/main/docs/technologies/http-jsonapi/validation.md#both-a-body-that-cannot-be-read).

## Test

A `@QuarkusTest` in `app-server`, shaped like tta's `ReservationReceiverTest`:
- valid input gives 201, and the Handler saw the value
- one test per constraint: the 400 is `application/problem+json` of the type `…/invalid-input`, and its `errors`
  entry has the pointer, the detail and the code
- `{}` gives 400 with an entry for every field
- an invalid request never reaches the Handler
- invalid JSON and an object where a value belongs give a 400 problem of the same type
- with a Text wire type, `"abc"` for a number gives `must be a number` with its pointer
- the second mapper's fallback, called directly (`receiver.mapWebApplicationException(new NotFoundException())`),
  since a request rarely reaches it: a 404 problem
