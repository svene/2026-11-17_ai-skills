---
name: validation
description: Add "parse, don't validate" input validation to a Quarkus project made by the tta Scaffolder, by applying the patch from `./ttaw diff --add validation` to the user's code with judgment, so untrusted input becomes a domain value only through parse() and invalid input is a 400 (HTTP) or a logged skip (Kafka). Use when the user asks for input validation, "parse, don't validate", replacing @Valid, converting further endpoints, or a validation conformance check in a tta project.
---

# Validation: parse, don't validate

Adds tta's validation Technique to a project that tta generated, keeping every change the user has made since, and keeps the technique there. tta's templates are the only source of the code; this skill fetches them as a patch for exactly this project, applies it, and does the part a patch can't: carrying the user's own rules into the domain value, fixing what clashes with them, and reporting what that changed.

Arguments: `$ARGUMENTS`

## The technique

The technique is defined in the tta repo, [docs/techniques/validation/README.md](https://github.com/svene/2026-12-06_tta/blob/main/docs/techniques/validation/README.md), with the rules and why. This section is how tta generates it in a Quarkus project.

Untrusted input from an inbound adapter becomes a domain value only through `parse(...)`, which returns either the value or the constraint violations. An ArchUnit rule in `app-server` turns a direct constructor call in an inbound module into a red `./mvnw verify`. tta's `reservation` slice is the reference shape (`Reservation`, `ParsedReservation`, `ReservationTest` in `core`); with Kafka, `order` too.

- A **domain value** in `core` is a record whose components carry Bean Validation constraints (`Reservation(@NotBlank String name, @Positive int persons)`). It implements a sealed `Parsed<Value>` whose only other case is `Parsed<Value>.Invalid(violations)`. There is no `Valid` wrapper ([RVALID-WRAPPER](https://github.com/svene/2026-12-06_tta/blob/main/docs/techniques/validation/README.md#rejected-alternatives)): the value itself is the success case.
- `parse(...)` validates the arguments against the canonical constructor's constraints and returns the value or `Invalid`. The compact constructor runs the same check and throws `IllegalArgumentException`: for **trusted data only** (tests, data the application produced itself, in-process events). Both go through `cross.validation.ConstructorValidation` on a constructor cached in a static field.
- Callers `switch` exhaustively over the result, without `default`. A new case is a compile error, not a forgotten branch.
- **Text input** (a form field, a field of a JSON API's Text wire type) gets a private, never-invoked constructor with the text parameters and their own constraints (`@Pattern(…, message = "must be a number")`) and a `parse(String, String)` that validates against it first. A non-number becomes a violation with a field name, not a 400 from Jackson. Limitation: when the text check fails, only the text violations are reported.
- **The rules live on the record, once.** Every boundary that parses into it (the JSON API, the htmx form, a Kafka consumer) enforces the same rules. A rule added as an annotation on a component applies everywhere at once.

**Why not …**

The tta repo's [Rejected alternatives](https://github.com/svene/2026-12-06_tta/blob/main/docs/techniques/validation/README.md#rejected-alternatives) give each one a ref; cite it when you tell the user why not.

- **`@Valid` on the Receiver parameter** ([RVALID-ON-WIRE-TYPE](https://github.com/svene/2026-12-06_tta/blob/main/docs/techniques/validation/README.md#rejected-alternatives)): it validates the Wire type, not the domain value, and is a second copy of the rules. The Handler can still be called with an unchecked value, and the violation is an exception mapped elsewhere, not a branch the adapter has to handle.
- **Deserializing straight into the domain type** ([RDESERIALIZE-INTO-DOMAIN](https://github.com/svene/2026-12-06_tta/blob/main/docs/techniques/validation/README.md#rejected-alternatives)): a violation becomes a 500, and it couples the wire format to the domain. The Receiver reads into its Wire type: on a JSON API a Text wire type, every value field `String` ([boundaries/http-jsonapi.md](references/boundaries/http-jsonapi.md#the-wire-type)).
- **Relying on the validator that comes in transitively** (e.g. through `quarkus-rest`): `core` must not depend on an adapter's choices. `core` declares `quarkus-hibernate-validator` itself.

**The rule.** `app-server`'s `devsupport/ValidationArchitectureTest` holds `inbound_adapters_construct_domain_values_only_via_parse`: no class in an `inbound-*` module may call a constructor of a type that implements a `Parsed*` interface. It is separate from triptych's `ArchitectureTest`, and the project owns it.

**Logging**, plain log calls:

| Line | Level | Where |
|---|---|---|
| `<OP>_RECEIVED <input>` | INFO | the Receiver, before `parse()` |
| `<OP>_INVALID <violations>` | WARN | the Receiver's invalid branch (Kafka: add topic/partition/offset) |
| `<OP>_PROCESSING <value>` | INFO | the Handler |

## Boundaries

Only the invalid branch differs between kinds of boundary:

| Boundary | Invalid input | Reference |
|---|---|---|
| HTTP JSON API (`inbound-http-jsonapi`) | 400 as `application/problem+json` problem details, `errors: [{detail, pointer}]` | [boundaries/http-jsonapi.md](references/boundaries/http-jsonapi.md) |
| HTML/htmx (`inbound-http-json-vm`) | 400 with `{route, vm: {…, errors: {field: message}}}`, re-rendered into the same target | [boundaries/http-json-vm.md](references/boundaries/http-json-vm.md) |
| Kafka (`inbound-kafka`) | WARN and skip by default; unprocessable → dead-letter topic | the kafka skill's [unprocessable-messages.md](../kafka/references/unprocessable-messages.md) |
| In-process events | none: trusted data, throwing constructor | [boundaries/in-process-events.md](references/boundaries/in-process-events.md) |
| anything else | | [boundaries/new-boundary.md](references/boundaries/new-boundary.md) |

400 (not 422) is the status for invalid input on every HTTP boundary. Every boundary maps the violations through one shared class, never through code in the Receiver: core's `cross.validation.FieldViolation.of(violations)` (the path from the input's root, sorted by path, then message; the field is its last node), and on top of it `cross.htmlrender.infra.FormErrors.of` for forms. The JSON API's 400 is built by the shared `cross.jsonapi.ProblemResponse.invalidInput(LOG, "<OP>_INVALID", violations)`, which turns the paths into JSON Pointers and also logs the invalid event; every other JSON API error (a Business rule's 409) goes through `ProblemResponse` too.

## Inputs

| Input | Default |
|---|---|
| project directory | the current directory |

**Never commit.** The changes are left for the user to review.

## Steps

1. **Check the precondition.** The project root must have `./ttaw` and `.tta-scaffolder.properties`. If either is missing, stop: the project was not made by the tta Scaffolder (0.6.0 or later). Tell the user to generate a project with tta and move their code into it; other projects are not supported. Nothing is changed. Windows is not supported (`ttaw` is a POSIX shell script).

   Then read `.tta-scaffolder.properties`. With `validation=true`, the technique is there already: run the conformance check ([references/conformance-check.md](references/conformance-check.md)), or, to convert more of the user's endpoints, follow [references/existing-project.md](references/existing-project.md). Otherwise go on.
2. **Get the reference patch.** Ask the user to commit or stash first if the working tree is not clean, so the result can be reviewed as one diff. Then:
   ```sh
   rm -rf target/tta
   mkdir -p target/tta
   ./ttaw diff --add validation --target target/tta/render > target/tta/validation.patch
   ```
   `target/tta/` is scratch inside the project: `target/` is git-ignored, and nothing is written outside the project. It starts empty because tta refuses a non-empty directory. Keep it until step 6's report is written (step 4 compares against the reference render in it), then delete it.
   Exit 2 is a usage error (for example, validation is already present): show the message and stop. Exit 1: show the error and stop. A missing JBang means the user has to install it (<https://www.jbang.dev>). Done when the patch is written. Read it whole before applying it.
3. **Apply it with judgment.** Before applying, render what tta generates for the current Choices (`./ttaw target/tta/ref --choices .tta-scaffolder.properties --non-interactive`; ignore its `.git`), and compare every file the patch replaces with its copy there, so you know what the user changed.
   - **User rules move into the domain value.** A check the user added to a demo `validate()` (for example `persons` at most 20 in `ReservationReceiver.validate()`) is a business rule. The patch deletes `validate()`; carry the rule into the record as a constraint on its component (`@Max(20) int persons`, with the message the user's check gave if it had its own), so `parse()` enforces it. A rule that no standard constraint expresses becomes a custom constraint or an `@AssertTrue` method on the record; ask the user if it is unclear. Never drop a rule silently.
   - **Behaviour that changes with it.** A rule on the record applies at every boundary that parses into it. If the user's rule was in one Receiver only (the JSON API), the htmx form and any Kafka consumer now enforce it too. That is the point of the technique, but it is a behaviour change: report it in step 6.
   - **Test data that clashes with a user rule.** tta's tests use values that are valid by tta's rules (`ReservationTest`, `ReservationUiTest`, the Playwright specs; for example 42 persons). Where a moved rule makes such a value invalid, change the test data to a value valid under the user's rule (and keep a test that the rule itself rejects the value). Do not weaken the rule to make a test pass.
   - **Renamed or deleted files.** Apply a hunk to the file the user renamed. For a slice the user deleted (`reservation`, `order`), leave its hunks out and say so. Files the user changed: `git apply --3way target/tta/validation.patch` merges where it can; resolve the rest by hand so the result has both the user's edits and the Technique's.
   - **The user's own slices** (a `customer` slice) are not touched by the patch. Do not convert them now; offer it at the end ([references/existing-project.md](references/existing-project.md)).
   - Watch the shared files the user may have edited: `core/pom.xml` (`quarkus-hibernate-validator`), `README.md` (the link to tta's `docs/techniques/validation/README.md` in `## Architecture`; keep the user's sections), `app-server/src/test/resources/archunit.properties`.
   - Copy generated files from `target/tta/render` where patching them is pointless. Apply the `.tta-scaffolder.properties` hunk (`validation=true`), so the recorded Choices stay right.

   Done when no conflict markers or `*.rej` files are left and every user rule found has a home on a domain value.
4. **Check conformance.** Go through the 16 rows of the checklist below against the changed project, one by one. Check the rows by hand, except in a project from tta 0.7 or later (`scaffolder-version` in `.tta-scaffolder.properties`) that has `ValidationArchitectureTest` and `ValidationConventionsTest` (both) in `app-server/src/test/java/`, not `@Disabled`: there `./mvnw verify` checks the rows marked in the Build column. Give a `yes` row the verdict `build` (`| <#> | <check, shortened> | build |`); step 5's green build confirms it, and a test that fails there is a finding, fixed like any other. Check the by-hand part of a `part` row and give it `clean` or `finding`. Where a row compares files, compare with the reference render in `target/tta/ref` (render it with `./ttaw target/tta/ref --choices .tta-scaffolder.properties --non-interactive` if it is not there yet). Fix a finding in what this skill added or merged now; leave a finding in the user's own code for the report. The output of this step is the filled-in table: one line per row, `| <#> | <check, shortened> | clean |` (also for a row that does not apply), or `| <#> | <check, shortened> | finding (<severity>): <file:line>, fixed / left for the user |`. Done when the table has all 16 rows, each `clean`, `finding` or `build`, and no major finding is left in what this skill changed.

   The rule only sees direct constructor calls in inbound modules. For a reflection-based construction or a mapper library, search for it too.

   | # | Check | Severity | Build (tta ≥ 0.7) |
   |---|---|---|---|
   | 1 | `ValidationArchitectureTest` failures: an inbound class calls a domain value's constructor. One finding per call. | major | yes |
   | 2 | `@Disabled` on `ValidationArchitectureTest` | major | yes |
   | 3 | `@Valid`, or constraint annotations, on a Receiver parameter or a Wire type in an `inbound-*` module | major | yes |
   | 4 | a Receiver that passes request fields to a Handler without `parse()`, or checks them inline | major | — |
   | 5 | a business rule checked in a Receiver or Handler instead of as a constraint on the domain value | major | — |
   | 6 | a `switch` over a `Parsed*` result with a `default` branch (it hides a new case) | minor | — |
   | 7 | a domain value that implements `Parsed*` but has no `parse()`, or whose `parse()` throws | major | part: a missing static `parse()`; by hand: a `parse()` that throws |
   | 8 | a domain value that validates in `parse()` with its own checks instead of `ConstructorValidation` | minor | part: no `ConstructorValidation.validateParameters` call; by hand: own checks beside it |
   | 9 | a Receiver that maps violations itself instead of through `FieldViolation.of`, `ProblemResponse.invalidInput` or `FormErrors.of` | minor | yes |
   | 10 | a JSON API Receiver that builds its own 400 or 409, or its own `application/problem+json` body, instead of calling `ProblemResponse` | minor | part: `json_api_answers_errors_through_problem_response` (`Response.Status.BAD_REQUEST` or `CONFLICT`, `BadRequestException`, `application/problem+json` outside `ProblemResponse`); by hand: a literal `status(400)` or `status(409)` |
   | 11 | a Receiver without `<OP>_RECEIVED`, or an invalid branch without `<OP>_INVALID` at WARN | minor | — |
   | 12 | a Kafka consumer that breaks the kafka skill's [unprocessable-messages.md](../kafka/references/unprocessable-messages.md) rules | major | — |
   | 13 | an HTTP invalid branch with a status other than 400 | minor | — |
   | 14 | `core` without its own `quarkus-hibernate-validator` dependency | minor | yes |
   | 15 | the README's `## Architecture` section lacks the link to tta's `docs/techniques/validation/README.md` | minor | yes |
   | 16 | a JSON API Receiver class with a `@POST`/`@PUT`/`@PATCH` method taking a body (a parameter without a JAX-RS annotation) that lacks the two unreadable-body `@ServerExceptionMapper` methods, for `MismatchedInputException` and `WebApplicationException` ([A body that cannot be read](references/boundaries/http-jsonapi.md#a-body-that-cannot-be-read)) | major | yes, when `ValidationArchitectureTest` has `json_api_receivers_map_unreadable_bodies`; otherwise by hand |
5. **Verify.** Run `./mvnw verify` (with Kafka, the tests need Docker). It also checks the fixes from step 4. Done when the build is green. A red test after moving a user rule is either clashing test data (fix the data) or a rule moved wrongly (fix the rule): decide which, and say so.
6. **Report:**
   - the conformance check: the filled-in table from step 4, all 16 rows, as it is;
   - what was added: `Parsed*` types and `parse()` on the generated domain values, `ConstructorValidation`, `FieldViolation`, the boundary mappers, `ValidationArchitectureTest`, the tests and the README link;
   - what was adapted: each user rule and the constraint it became; each test value changed because of it; every file where the patch did not apply as is;
   - behaviour changes: every boundary that now enforces a rule it did not before (for example "the htmx form now rejects more than 20 persons too"), any response body that changed for clients;
   - the user's own endpoints that still take input without `parse()`, and the offer to convert them one by one.
