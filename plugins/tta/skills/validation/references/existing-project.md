# Converting the user's own endpoints

For a tta project with `validation=true` whose own slices still take input without `parse()`: Hand-written validation, `@Valid`, or no check at all. The infrastructure (`tta-validation` and its processor, `ProblemResponse`, `FieldConstraints` with an HTML UI, `ValidationArchitectureTest`) is there already. The work runs in **stages**, one endpoint or consumer each. Each stage is confirmed before it starts and ends on a green `./mvnw verify`, so the user can commit between stages. Never commit yourself.

The pattern for every stage is tta's `reservation` slice in this project (or its copy in the reference render, `./ttaw target/tta/check --choices .tta-scaffolder.properties --non-interactive`, after `rm -rf target/tta/check` (tta refuses a non-empty directory; `target/` is git-ignored), if the user changed or deleted it): `Reservation`, `ReservationTest`, `ReservationReceiver`, and with an HTML UI `ReservationActionReceiver`, `ReservationFormVM` and the form's template. Follow its shape; don't write the pieces from memory.

## Stage 1..n: one endpoint or consumer per stage

1. **Choose.** The user names the endpoint or consumer. To help, list the candidates, each with a file reference:
   - every `@Valid` in `inbound-*` modules
   - every Receiver method that passes request fields straight to a Handler, or checks them inline
   - every Kafka consumer that maps a message to a Handler call without `parse()`
2. **Confirm** the stage with one line: `<Receiver>.<method>: @DomainValue <Value> in core feature.<x>, <boundary>, <what goes: validate(), @Valid>` and wait for a yes.
3. **The domain value.** Reuse a domain value the Handler already takes, if there is one. Otherwise create `<Value>` in `core`'s `feature.<x>`. Give it `Reservation`'s shape: `@DomainValue`, `implements Parsed<Value>`, a constructor that calls `<Value>Constraints.requireValid(…)`, and a `parse(…)` that calls `<Value>Constraints.parse(…)`. The processor generates `Parsed<Value>` and `<Value>Constraints` at the next compile; don't write them. Move the Wire type's constraints and any inline checks onto the record's components. A message of the user's own becomes a key, with its text in `ValidationMessages.properties` and in each language file. Add the `@TextForm` constructor and its `parse(String, …)` only if a component arrives as text that has to become a number or another type.
4. **The Handler** takes the domain value instead of primitives or the Wire type. Its other callers (tests, other Receivers) are trusted, or they go through `parse()` too.
5. **The Receiver.**
   - The Wire type (the request record) stays the wire format. Remove its constraint annotations and the `@Valid` on the parameter. On a JSON API, offer to make it a Text wire type (every value field `String`, the text overload of `parse()`); keep a Typed wire type if the user wants it ([boundaries/http-jsonapi.md](boundaries/http-jsonapi.md#the-wire-type)). A JSON API Receiver class without the two unreadable-body mappers gets them ([A body that cannot be read](boundaries/http-jsonapi.md#a-body-that-cannot-be-read)).
   - Log `<OP>_RECEIVED`.
   - Switch on `parse()`. The invalid branch follows the boundary's reference in `boundaries/` (Kafka: the kafka skill's `unprocessable-messages.md`), and maps the violations through `FieldViolation.of` and, over HTTP, `ProblemResponse.invalidInput`. A Receiver with its own mapping code switches to the shared one, and a JSON API Receiver that builds its own 400 switches to `ProblemResponse.invalidInput(LOG, "<OP>_INVALID", …)`: problem details ([boundaries/http-jsonapi.md](boundaries/http-jsonapi.md)).
   - A form also gets its Field constraints: the View model and the template follow [boundaries/http-json-vm.md](boundaries/http-json-vm.md#the-form).
   - If an exception mapper for `ConstraintViolationException` now has no other user, tell the user. Don't remove it unasked.
6. **Tests.**
   - A unit test of `parse` in `core`, shaped like `ReservationTest`: a valid value, each violation, and non-numeric text if there is a text overload.
   - The existing endpoint tests must stay green. If they asserted the old 400 body, update them to the new shape, and tell the user that the response body changed for clients.
   - Add a test for each violation the old tests did not cover.

Done when `./mvnw verify` is green. Report the stage, including every boundary that now enforces a rule it did not before, then offer the next candidate.

If `ValidationArchitectureTest` fails on a class the user made (an inbound class constructing a type whose interface starts with `Parsed`), or on a hand-written `Parsed…` type that is no `@DomainValue`, show the violations and ask whether to convert that endpoint first or rename the interface. Don't disable the rule.
