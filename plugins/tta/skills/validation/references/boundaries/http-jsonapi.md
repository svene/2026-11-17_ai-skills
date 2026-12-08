# Boundary: HTTP JSON API (`inbound-http-jsonapi`)

The caller is synchronous, so the invalid branch answers it: **400** with every violation, as
[problem details](https://github.com/svene/2026-12-06_tta/blob/main/docs/technologies/http-jsonapi/README.md#errors-are-problem-details)
(RFC 9457, [ADR 0003](https://github.com/svene/2026-12-06_tta/blob/main/docs/adr/0003-http-errors-are-problem-details.md)).
tta's `ReservationReceiver` is the pattern.

## The body

Content type `application/problem+json`, the type `<base>/invalid-input` (base from `problem.base-uri`), one
`errors` entry per violation, sorted by pointer, then detail:

```json
{
  "type": "https://example.org/problems/invalid-input",
  "title": "Invalid input",
  "status": 400,
  "errors": [{ "detail": "must be a number", "pointer": "#/persons" }]
}
```

- **`detail`** is the violation's message, **`pointer`** a JSON Pointer to the offending value in the request
  body, made from the violation's path: `#/persons`, `#/items/1/quantity` for an item of a list, `#` for the whole
  body. Hibernate Validator reports a constructor parameter as `Reservation.persons`, so the pointer is `#/persons`.
  This works when the DTO's field names match the record's components; when they differ, rename the fields of the
  mapped violations in that Receiver.
- No `detail` at the top level and no `instance`: the type, `title` and `errors` say it all.
- A Business rule is not validation: its `409` is problem details too, with its own `ProblemType` constant and its
  data in extension members (`ProblemResponse.of(LOG, "<OP>_REJECTED", ProblemType.INSUFFICIENT_STOCK, Map.of("shortages", …))`).

## The shape

- **The DTO stays the wire format**: a plain record (`ReservationJson`), with no constraint annotations and no `@Valid`.
  Numbers the user types are `String` on the wire, so `"abc"` reaches `parse(String, String)` and becomes a
  violation with a field name, not a Jackson error without one. If the API must accept JSON numbers only, keep the
  number type and accept Jackson's 400 for the wrong type.
- **A null body** (an empty request) is answered before `parse()`, with the pointer `#`:
  `ProblemResponse.invalidInput(LOG, "<OP>_INVALID", List.of(new FieldViolation(List.of(), "must not be empty")))`.
  A missing field arrives as `null` and is reported by the domain's `@NotBlank` (on the text constructor).
- **The method** logs `<OP>_RECEIVED`, then switches exhaustively over `<Value>.parse(…)`: the value goes to the
  Handler and answers 201; `Parsed<Value>.Invalid` answers
  `ProblemResponse.invalidInput(LOG, "<OP>_INVALID", invalid.violations())`.
- **The mapping is shared, not per Receiver.** `cross.jsonapi` holds `ProblemDetail` (the body, with the nested
  `Error(detail, pointer)`), `ProblemType` (the closed set of types: `INVALID_INPUT`, one constant per Business
  rule) and `ProblemResponse`. `ProblemResponse.invalidInput` turns core's `cross.validation.FieldViolation`s into
  `errors` entries, logs `<OP>_INVALID` at WARN on the Receiver's own logger and builds the 400. The Receiver
  passes its logger and its event name, so the log keeps the Receiver's category and `<OP>_INVALID` stays visible
  in the Receiver. Never build the body or the 400 in a Receiver.

No exception mapper is involved in validation: the 400 is built in the method from the switch.

Before ADR 0003 (tta before the release that carries it) the body was `[{"field", "message"}]`, built by
`cross.jsonapi.ViolationJson.of` and `BadRequest.of`. A project still generated that way keeps them until it is
regenerated or migrated; don't mix the two in one module.

## Test

A `@QuarkusTest` in `app-server`, shaped like tta's `ReservationReceiverTest`:
- valid input gives 201, and the Handler saw the value
- one test per constraint: the 400 is `application/problem+json` of the type `…/invalid-input`, and its `errors`
  entry has the pointer and the detail
- `{}` gives 400 with an entry for every field
- an invalid request never reaches the Handler
