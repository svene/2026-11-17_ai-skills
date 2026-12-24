---
name: validation
description: Add "parse, don't validate" input validation to a Quarkus project made by the tta Scaffolder, by applying the patch from `./ttaw diff --add validation` to the user's code with judgment, so untrusted input becomes a domain value only through parse() and invalid input is a 400 (HTTP) or a logged skip (Kafka). Use when the user asks for input validation, "parse, don't validate", replacing @Valid, converting further endpoints, or a validation conformance check in a tta project.
---

# Validation: parse, don't validate

Adds tta's validation Technique to a project that tta generated, keeping every change the user has made since, and keeps the technique there. tta's templates are the only source of the code; this skill fetches them as a patch for exactly this project, applies it, and does the part a patch can't: carrying the user's own rules into the domain value, fixing what clashes with them, and reporting what that changed.

Arguments: `$ARGUMENTS`

## The technique

The technique is defined in the tta repo, [docs/techniques/validation/README.md](https://github.com/svene/2026-12-06_tta/blob/main/docs/techniques/validation/README.md), with the rules and why. This section is how tta generates it in a Quarkus project.

Every tta project validates. Without this Technique it has [Hand-written validation](https://github.com/svene/2026-12-06_tta/blob/main/GLOSSARY.md#validation): a `validate()` in each Receiver, one `if` per rule, which accepts or rejects the input but produces no Domain value. The Technique replaces it.

Untrusted input from an inbound adapter becomes a domain value only through `parse(...)`, which returns either the value or the constraint violations. An ArchUnit rule in `app-server` turns a direct constructor call in an inbound module into a red `./mvnw verify`. tta's `reservation` and `order` slices are the reference shape (`Reservation` and `ReservationTest` in `core`).

- A **domain value** in `core` is one hand-written record, marked `@DomainValue`, whose components carry Bean Validation constraints. The rest of it is one-liners:
  ```java
  @DomainValue
  public record Reservation(@NotBlank String name, @Positive int persons) implements ParsedReservation {

      public Reservation {
          ReservationConstraints.requireValid(name, persons);
      }

      @TextForm
      private Reservation(@NotBlank String name,
              @NotBlank @Pattern(regexp = "\\s*([+-]?\\d{1,9}\\s*)?", message = "{org.acme.shop.Number.message}") String persons) {
          this(name, Integer.parseInt(persons.trim()));
      }

      public static ParsedReservation parse(String name, int persons) {
          return ReservationConstraints.parse(name, persons);
      }

      public static ParsedReservation parse(String name, String persons) {
          return ReservationConstraints.parse(name, persons);
      }
  }
  ```
- **The parsing is generated.** At each build the annotation processor `tta-validation-processor` writes `ParsedReservation` and `ReservationConstraints` into `core/target/generated-sources/annotations`. Never write or edit them by hand. `ParsedReservation` is a sealed interface with two cases: the record itself and `ParsedReservation.Invalid(violations)`. There is no `Valid` wrapper ([RVALID-WRAPPER](https://github.com/svene/2026-12-06_tta/blob/main/docs/techniques/validation/README.md#rejected-alternatives)). Until the first compile an IDE marks both types as missing.
- **The plumbing is a library.** `@DomainValue`, `@TextForm`, `ConstructorValidation`, `FieldViolation` and `MessageCode` come from `tta-validation` (`io.github.svene.tta.validation`), a dependency of `core`. The processor is named in `annotationProcessorPaths` of `maven-compiler-plugin`, in `core` (the Maven build) and in `app-server` (`quarkus:dev` uses that module's processors for every module). It is never a dependency: since JDK 23 the compiler runs no processor it merely finds on the class path.
- `parse(...)` checks the arguments against the constraints and returns the value or `Invalid`. The constructor runs the same check and throws `IllegalArgumentException`: for **trusted data only** (tests, data the application produced itself, in-process events).
- Callers `switch` exhaustively over the result, without `default`. A new case is a compile error, not a forgotten branch.
- **Text input** (a form field, a field of a JSON API's Text wire type) goes through the text form: the private, never-invoked `@TextForm` constructor, one `String` per component in the same order and with the same names, with constraints that make the conversion succeed. `parse(String, String)` checks it first. A non-number becomes a violation with a field name, not a 400 from Jackson. Leave the text form out where no input arrives as text. Limitation: when the text check fails, only the text violations are reported.
- **Messages have codes.** A violation carries the English text and a [Message code](https://github.com/svene/2026-12-06_tta/blob/main/docs/techniques/validation/README.md#message-codes) with parameters: the constraint's message key and attributes. A constraint's own message is therefore a key, `message = "{<package>.<Name>.message}"`, never text written out: that has no code and stays English for every user. Its English text goes into `core/src/main/resources/ValidationMessages.properties`, and its translation into each language file of `inbound-http-json-vm`'s `messages/` folder except `en.json` (a region file such as `pt-BR.json` needs only what differs from its language). Problem details and view models carry codes and parameters, and the translation happens where the templates run. The code is published with the API: don't rename it.
- **The rules live on the record, once.** Every boundary that parses into it (the JSON API, the form, a Kafka consumer) enforces the same rules, and a form's Field constraints, which the browser checks, are read from it too. A rule added as an annotation on a component applies everywhere at once.

An older project has its own version's shape. Before tta 1.11, `ParsedXxx` was hand-written and `ConstructorValidation` and `FieldViolation` were classes of `core`. Follow its reference render, not the shape above.

**Why not …**

The tta repo's [Rejected alternatives](https://github.com/svene/2026-12-06_tta/blob/main/docs/techniques/validation/README.md#rejected-alternatives) give each one a ref; cite it when you tell the user why not.

- **`@Valid` on the Receiver parameter** ([RVALID-ON-WIRE-TYPE](https://github.com/svene/2026-12-06_tta/blob/main/docs/techniques/validation/README.md#rejected-alternatives)): it validates the Wire type, not the domain value, and is a second copy of the rules. The Handler can still be called with an unchecked value, and the violation is an exception mapped elsewhere, not a branch the adapter has to handle.
- **Deserializing straight into the domain type** ([RDESERIALIZE-INTO-DOMAIN](https://github.com/svene/2026-12-06_tta/blob/main/docs/techniques/validation/README.md#rejected-alternatives)): a violation becomes a 500, and it couples the wire format to the domain. The Receiver reads into its Wire type: on a JSON API a Text wire type, every value field `String` ([boundaries/http-jsonapi.md](references/boundaries/http-jsonapi.md#the-wire-type)).
- **Relying on the validator that comes in transitively** (e.g. through `quarkus-rest`): `core` must not depend on an adapter's choices. `core` declares `quarkus-hibernate-validator` itself.

**The rules.** `app-server`'s `devsupport/ValidationArchitectureTest` checks that

- no class in an `inbound-*` module calls a constructor of a type that implements a `Parsed*` interface, declares a constraint or uses `@Valid`, or reads a `ConstraintViolation` itself;
- every type that implements a `Parsed*` interface has a static `parse()` and is a `@DomainValue`. A domain value for a whole list keeps a hand-written `Parsed*` ([Lists](https://github.com/svene/2026-12-06_tta/blob/main/docs/techniques/validation/quarkus.md#the-domain-value)), so a project that adds one adds an exception for that type.

`ValidationConventionsTest` next to it checks files: the first test is not `@Disabled`, `core` declares its validator, the README links the guide. Both are separate from triptych's `ArchitectureTest`, and the project owns them.

**Logging**, plain log calls:

| Line | Level | Where |
|---|---|---|
| `<OP>_RECEIVED <input>` (a form: `<OP>_FORM_RECEIVED`) | INFO | the Receiver, before `parse()` |
| `<OP>_INVALID <violations>` (a form: `<OP>_FORM_INVALID`) | WARN | the Receiver's invalid branch; over HTTP `ProblemResponse.invalidInput` logs it |
| `<OP>_PROCESSING <value>`, or what it did (tta's `RESERVATION_REQUESTED`) | INFO | the Handler |

## Boundaries

Only the invalid branch differs between kinds of boundary:

| Boundary | Invalid input | Reference |
|---|---|---|
| HTTP JSON API (`inbound-http-jsonapi`) | 400 as `application/problem+json` problem details, `errors: [{detail, pointer, code, params}]` | [boundaries/http-jsonapi.md](references/boundaries/http-jsonapi.md) |
| an HTML form (`inbound-http-json-vm`, any HTML UI) | the same 400 problem details; the browser shows each violation at its field, nothing is swapped | [boundaries/http-json-vm.md](references/boundaries/http-json-vm.md) |
| Kafka (`inbound-kafka`) | WARN and skip by default; unprocessable → dead-letter topic | the kafka skill's [unprocessable-messages.md](../kafka/references/unprocessable-messages.md) |
| In-process events | none: trusted data, throwing constructor | [boundaries/in-process-events.md](references/boundaries/in-process-events.md) |
| anything else | | [boundaries/new-boundary.md](references/boundaries/new-boundary.md) |

400 (not 422) is the status for invalid input on every HTTP boundary. Every boundary maps the violations through the shared `FieldViolation.of(violations)`, never through code in the Receiver: the path from the input's root, the message, its code and parameters, sorted by path, then message. Both HTTP modules build the 400 with `ProblemResponse.invalidInput(LOG, "<OP>_INVALID", FieldViolation.of(invalid.violations()))` from the library `tta-http`, which turns the paths into JSON Pointers and also logs the invalid event. Every other error of theirs (a Business rule's 409) goes through `ProblemResponse` too.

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
   - **User rules move into the domain value.** A check the user added to the Hand-written validation, a demo `validate()` (for example `persons` at most 20 in `ReservationReceiver.validate()`) is a constraint of the domain. The patch deletes `validate()`; carry the rule into the record as a constraint on its component (`@Max(20) int persons`), so `parse()` enforces it. If the user's check had its own wording, keep it through a message key: `@Max(value = 20, message = "{<package>.PersonsLimit.message}")`, the text in `ValidationMessages.properties`, a translation in each language file. A rule on one component that no standard constraint expresses becomes a custom constraint on it. A rule across components becomes a custom cross-parameter constraint on the record's constructor (`@SupportedValidationTarget(ValidationTarget.PARAMETERS)`), whose validator names the offending component with `addParameterNode(<index>)`, or the violation has no usable path. Never use an `@AssertTrue` method or a constraint on the record type: `parse()` checks the constructor's parameters only, so neither would ever run. Ask the user if a rule is unclear, and never drop one silently.
   - **Behaviour that changes with it.** A rule on the record applies at every boundary that parses into it. If the user's rule was in one Receiver only (the JSON API), the form and any Kafka consumer now enforce it too, and the browser blocks the form before it is sent (`max="20"`). That is the point of the technique, but it is a behaviour change: report it in step 6.
   - **Test data that clashes with a user rule.** tta's tests use values that are valid by tta's rules (`ReservationTest`, `ReservationReceiverTest`, `ReservationUiTest`, the Playwright specs; for example the text `" 42 "`). Where a moved rule makes such a value invalid, change the test data to a value valid under the user's rule (and keep a test that the rule itself rejects the value). Tests that compare a form's whole Field constraints (`formRouteAnswersTheFieldConstraints`) get the rule's attribute, `"max", "20"`. Do not weaken the rule to make a test pass.
   - **Renamed or deleted files.** Apply a hunk to the file the user renamed. For a slice the user deleted (`reservation`, `order`), leave its hunks out and say so. Files the user changed: `git apply --3way target/tta/validation.patch` merges where it can; resolve the rest by hand so the result has both the user's edits and the Technique's.
   - **The user's own slices** (a `customer` slice) are not touched by the patch. Do not convert them now; offer it at the end ([references/existing-project.md](references/existing-project.md)).
   - Watch the shared files the user may have edited: `core/pom.xml` (`quarkus-hibernate-validator`, `tta-validation`, the processor path), `app-server/pom.xml` (the processor path), `inbound-http-json-vm/pom.xml` and `bundle.mjs` (the validation messages of each language), `README.md` (the link to tta's `docs/techniques/validation/README.md` in `## Architecture`; keep the user's sections), `app-server/src/test/resources/archunit.properties`.
   - **Languages the user added.** The patch translates tta's own message (`<package>.Number.message`) in `de.json` only. Add it to every other language file the user has. If the project has a `ValidationMessages.properties` already, add the key to it.
   - **With `openapi=true`**, state a moved rule in the spec's request schemas too (`maximum: 20`), in every HTTP module that has the field, as tta does for its own constraints.
   - Copy generated files from `target/tta/render` where patching them is pointless. Apply the `.tta-scaffolder.properties` hunk (`validation=true`), so the recorded Choices stay right.

   Done when no conflict markers or `*.rej` files are left and every user rule found has a home on a domain value.
4. **Check conformance.** Go through the 17 rows of the checklist below against the changed project, one by one. Check the rows by hand, except in a project from tta 0.7 or later (`scaffolder-version` in `.tta-scaffolder.properties`) that has `ValidationArchitectureTest` and `ValidationConventionsTest` (both) in `app-server/src/test/java/`, not `@Disabled`: there `./mvnw verify` checks the rows marked in the Build column. Give a `yes` row the verdict `build` (`| <#> | <check, shortened> | build |`); step 5's green build confirms it, and a test that fails there is a finding, fixed like any other. Check the by-hand part of a `part` row and give it `clean` or `finding`. Where a row compares files, compare with the reference render in `target/tta/ref` (render it with `./ttaw target/tta/ref --choices .tta-scaffolder.properties --non-interactive` if it is not there yet). Fix a finding in what this skill added or merged now; leave a finding in the user's own code for the report. The output of this step is the filled-in table: one line per row, `| <#> | <check, shortened> | clean |` (also for a row that does not apply), or `| <#> | <check, shortened> | finding (<severity>): <file:line>, fixed / left for the user |`. Done when the table has all 17 rows, each `clean`, `finding` or `build`, and no major finding is left in what this skill changed.

   The parse rule only sees direct constructor calls in inbound modules. For a reflection-based construction or a mapper library, search for it too.

   The JSON API's error rules (errors through `ProblemResponse`, the unreadable-body mappers) hold without validation too, so the triptych skill's conformance check has them.

   | # | Check | Severity | Build (tta ≥ 0.7) |
   |---|---|---|---|
   | 1 | `ValidationArchitectureTest` failures: an inbound class calls a domain value's constructor. One finding per call. | major | yes |
   | 2 | `@Disabled` on `ValidationArchitectureTest` | major | yes |
   | 3 | `@Valid`, or constraint annotations, on a Receiver parameter or a Wire type in an `inbound-*` module | major | yes |
   | 4 | a Receiver that passes request fields to a Handler without `parse()`, or checks them inline | major | — |
   | 5 | a rule on the values alone checked in a Receiver or Handler, or in an `@AssertTrue` method or a constraint on the record type, which `parse()` never runs, instead of as a constraint on the domain value's components or constructor (a rule that needs state stays in the Handler) | major | — |
   | 6 | a `switch` over a `Parsed*` result with a `default` branch (it hides a new case) | minor | — |
   | 7 | a domain value that implements `Parsed*` but has no `parse()`, or whose `parse()` throws | major | part: a missing static `parse()`; by hand: a `parse()` that throws |
   | 8 | a domain value that is not a `@DomainValue`, or whose constructor or `parse()` does more than call its generated `<Value>Constraints` | minor | part: a missing `@DomainValue`; by hand: own checks beside the generated call |
   | 9 | a Receiver that maps violations itself instead of through `FieldViolation.of` and `ProblemResponse.invalidInput` | minor | yes |
   | 10 | a Receiver without `<OP>_RECEIVED`, or an invalid branch without `<OP>_INVALID` at WARN (a form: `<OP>_FORM_…`) | minor | — |
   | 11 | a Kafka consumer that breaks the kafka skill's [unprocessable-messages.md](../kafka/references/unprocessable-messages.md) rules | major | — |
   | 12 | an HTTP invalid branch with a status other than 400 | minor | — |
   | 13 | `core` without its own `quarkus-hibernate-validator` dependency | minor | yes |
   | 14 | the README's `## Architecture` section lacks the link to tta's `docs/techniques/validation/README.md` | minor | yes |
   | 15 | `tta-validation-processor` missing from `annotationProcessorPaths` in `core/pom.xml` or `app-server/pom.xml` (without the second, only dev mode breaks), or declared as a dependency | major | — |
   | 16 | a form that does not follow [boundaries/http-json-vm.md](references/boundaries/http-json-vm.md): a hand-written `type`, `required`, `min`, `max` or `maxlength` in the template, a View model without `FieldConstraints.of` and `FieldConstraints.messages`, or one with an `errors` map | minor | — |
   | 17 | a constraint message written out instead of a key, or a key without its text in `ValidationMessages.properties` or its translation in a language file | minor | — |
5. **Verify.** Run `./mvnw verify` (with Kafka, the tests need Docker). It also checks the fixes from step 4. Done when the build is green. A red test after moving a user rule is either clashing test data (fix the data) or a rule moved wrongly (fix the rule): decide which, and say so.
6. **Report:**
   - the conformance check: the filled-in table from step 4, all 17 rows, as it is;
   - what was added: `@DomainValue`, the constraints and `parse()` on the domain values, the library and its annotation processor, `ValidationMessages.properties` and the translations, `FieldConstraints` for the forms, `ValidationArchitectureTest` and `ValidationConventionsTest`, the tests and the README link;
   - what was adapted: each user rule and the constraint it became; each test value changed because of it; every file where the patch did not apply as is;
   - behaviour changes: every boundary that now enforces a rule it did not before (for example "the form now rejects more than 20 persons too"), any response body that changed for clients (each violation now has a `code` and `params`);
   - the user's own endpoints that still take input without `parse()`, and the offer to convert them one by one.
