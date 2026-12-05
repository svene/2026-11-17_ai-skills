# Validation conformance check

For a tta project with `validation=true`. Find every deviation, fix only what the user approves, and never commit. The reference for the generated pieces is the reference render: what tta generates for this project's current Choices, `./ttaw target/tta/check --choices .tta-scaffolder.properties --non-interactive`, after `rm -rf target/tta/check` (tta refuses a non-empty directory; `target/` is git-ignored) (ignore its `.git`; it needs git `user.name` and `user.email`).

## 1. Make sure the rule runs

`app-server` must hold `devsupport/ValidationArchitectureTest` and `src/test/resources/archunit.properties` with `archRule.failOnEmptyShould=true`; `core` must hold `cross/validation/ConstructorValidation` and `FieldViolation`. A missing one is a major finding; restore it from the reference render. The project owns these files: compare them with the reference render and report any rule it has weakened or removed.

Done when surefire reports `ValidationArchitectureTest` as run.

## 2. Collect findings

Run `./mvnw verify`, then walk the checklist. Every row is either a finding or confirmed clean.

| Check | Severity |
|---|---|
| `ValidationArchitectureTest` failures: an inbound class calls a domain value's constructor. One finding per call. | major |
| `@Disabled` on `ValidationArchitectureTest` | major |
| `@Valid`, or constraint annotations, on a Receiver parameter or a DTO in an `inbound-*` module | major |
| a Receiver that passes request fields to a Handler without `parse()`, or checks them inline | major |
| a business rule checked in a Receiver or Handler instead of as a constraint on the domain value | major |
| a `switch` over a `Parsed*` result with a `default` branch (it hides a new case) | minor |
| a domain value that implements `Parsed*` but has no `parse()`, or whose `parse()` throws | major |
| a domain value that validates in `parse()` with its own checks instead of `ConstructorValidation` | minor |
| a Receiver that maps violations itself instead of through `FieldViolation.of`, `ViolationJson.of` or `FormErrors.of` | minor |
| a JSON API Receiver that builds its own 400 instead of calling `BadRequest.of` | minor |
| a Receiver without `<OP>_RECEIVED`, or an invalid branch without `<OP>_INVALID` at WARN | minor |
| a Kafka consumer that breaks the kafka skill's [unprocessable-messages.md](../../kafka/references/unprocessable-messages.md) rules | major |
| an HTTP invalid branch with a status other than 400 | minor |
| `core` without its own `quarkus-hibernate-validator` dependency | minor |
| the README's `## Architecture` section lacks the validation.md link | minor |

The rule only sees direct constructor calls in inbound modules. For a reflection-based construction or a mapper library, search for it too.

Done when every checklist row is marked either finding or clean.

## 3. Report and fix

Show the findings grouped by severity, each with a file reference and the fix (the stage steps in [existing-project.md](existing-project.md) for a Receiver). Ask which to fix. Apply the approved fixes, then run `./mvnw verify` again. Done when the approved fixes are applied and the build is green.
