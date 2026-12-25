# Boundary: an HTML form (`inbound-http-json-vm`)

This module belongs to the project's HTML UI (`ui=` in `.tta-scaffolder.properties`): with `htmx-hono`, to the
htmx-hono skill, which defines the `{route, vm}` Envelope and the shape of a page. This reference covers what
`parse()` changes in a form, and holds for every UI; where the UIs differ, it says so. If the module does not exist,
don't create it here: the UI comes from tta. The rules and their reasons:
[HTTP JSON view models with validation](https://github.com/svene/2026-12-06_tta/blob/main/docs/technologies/http-json-vm/validation.md),
[ADR 0005](https://github.com/svene/2026-12-06_tta/blob/main/docs/adr/0005-form-errors-are-problem-details.md).

A form is checked twice from one set of constraints, the domain value's: by the browser before it is sent, for the
user, and by `parse()` on the server, the only check that counts.

## The action

A form posts to a method of the feature's `<X>ActionReceiver`, tta's `ReservationActionReceiver` being the pattern.
Its fields arrive as text: `@FormParam String` (with `openapi=true`, the generated Contract's `String` parameters),
passed to the text overload `<Value>.parse(String, …)`, so an empty or non-numeric field is a violation. An `int`
`@FormParam` fails with a bare 400 before the method runs.

```java
LOG.infof("RESERVATION_FORM_RECEIVED name=%s persons=%s", name, persons);
return switch (Reservation.parse(name, persons)) {
    case Reservation reservation -> {
        Booking booking = reservationHandler.request(reservation);
        uiEventsSSE.broadcast(UiEventName.ReservationAccepted.name(), String.valueOf(booking.id()));
        yield Response.noContent().header(HtmxHeaders.HX_TRIGGER, UiEventName.ReservationAccepted.name()).build();
    }
    case ParsedReservation.Invalid invalid ->
        ProblemResponse.invalidInput(LOG, "RESERVATION_FORM_INVALID", FieldViolation.of(invalid.violations()));
};
```

- **Valid:** call the Handler, then 204 with the feature's `UiEventName` in `HX-Trigger`.
- **Invalid:** the same 400 problem details as the JSON API ([the body](http-jsonapi.md#the-body)), one `errors` entry
  per violation with its pointer, code and parameters. Never an Envelope with a 4xx: the form is not re-rendered, so
  the input stays as typed. 400, not 422.
- **A Business rule** answers its 409 through `ProblemResponse.of` with its constant of the module's
  `cross.problem.ActionProblem`. It is shown as text for the whole form.

`ArchitectureTest.json_vm_answers_errors_through_problem_response` checks it, with or without this Technique.

## The form

**The View model** carries the Field constraints and, per validity state of the browser, the Message code, both read
from the domain value and built once:

```java
@RegisterForReflection
public record ReservationFormVM(Map<String, Map<String, String>> constraints,
        Map<String, Map<String, MessageCode>> messages) {
    public static final ReservationFormVM EMPTY = new ReservationFormVM(
        FieldConstraints.of(Reservation.class), FieldConstraints.messages(Reservation.class));
}
```

No `errors` map, no submitted values, no text. `FieldConstraints` is the module's `cross.htmlrender.infra` class. It
maps the constraints a browser knows (`@NotBlank`, `@Min`, `@Max`, `@Positive`, `@Size`, `@Email`, a simple
`@Pattern`, and the types `int`, `long` and `LocalDate`); any other is checked on the server only. With Hand-written validation the
View model has a `constraints` map written by hand, a copy of `validate()`, and no `messages`: replace the one and add
the other.

**The template** spreads both onto each input, whose `name` is the record component's name:

| UI | Input |
|---|---|
| `htmx-hono`, `hono-in-front`, `hono-behind` | `<input name="persons" ${attrs(vm.constraints.persons, vm.messages.persons)}>` |
| `jablona` | `<input name="persons" ${attrs(vm.constraints().get("persons"), vm.messages().get("persons"))}>` |

- No `type`, `required`, `min`, `max` or `maxlength` written by hand beside it.
- The form has `hx-swap="none"` and a `<p data-form-problems></p>` for what belongs to no field.
- The submit button is never disabled: the browser's check on submit shows the user which field to fix.

**The `form-problems` extension** (generated with every UI: `form-problems.ts`, with `jablona` `form-problems.js`) sets each violation on the field its
pointer names, through the browser's Constraint Validation API, and clears it when the user types. If the field is then
invalid for another reason (1.5 persons: `step`), it sets the text for that at once: Firefox keeps its message open, and
before tta 2.4.2 showed its own text there. The extension only shows ready text. Don't write code per form for it.

## The texts

The server sends codes and English only. The text in the user's language is looked up in the Message catalog where the
templates run: in the browser with `htmx-hono`, in the Hono server with `hono-in-front` and `hono-behind`, in Quarkus's
templates with `jablona`. The build takes the translations of the standard constraints from Hibernate Validator. A
message of the project's own needs three things: a key in the annotation, its English text in `core`'s
`ValidationMessages.properties`, and an entry in each language file of the module's `messages/` folder except
`en.json`. With the TypeScript templates (every UI but `jablona`), dev mode does not
pick up a changed `ValidationMessages.properties`: run `./mvnw verify`.

## Test

Extend the feature's `<X>UiTest` in `app-server`, shaped like `ReservationUiTest`:
- an invalid POST answers 400, `application/problem+json`, of the type `…/invalid-input`, with pointer, detail and code
  per field
- one test per constraint, a non-numeric and a blank number included
- the form's route answers the Field constraints and the codes of the validity states
- a valid POST answers 204 with its event

Browser tests belong to the Playwright skill.
