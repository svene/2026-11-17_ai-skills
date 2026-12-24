# Validation conformance check

For a tta project with `validation=true`. Find every deviation, fix only what the user approves, and never commit. The reference for the generated pieces is the reference render: what tta generates for this project's current Choices, `./ttaw target/tta/check --choices .tta-scaffolder.properties --non-interactive`, after `rm -rf target/tta/check` (tta refuses a non-empty directory; `target/` is git-ignored) (ignore its `.git`; it needs git `user.name` and `user.email`).

## 1. Make sure the rule runs

`app-server` must hold `devsupport/ValidationArchitectureTest` (from tta 0.7 also `devsupport/ValidationConventionsTest`) and `src/test/resources/archunit.properties` with `archRule.failOnEmptyShould=true`; `core` must depend on `tta-validation`, and `core` and `app-server` must name `tta-validation-processor` in `annotationProcessorPaths` (before tta 1.11, `core` holds `cross/validation/ConstructorValidation` and `FieldViolation` instead). A missing one is a major finding; restore it from the reference render. The project owns these files: compare them with the reference render and report any rule it has weakened or removed.

Done when surefire reports `ValidationArchitectureTest` as run.

## 2. Collect findings

Run `./mvnw verify`, then walk the checklist. The checklist is the table in step 4 of [SKILL.md](../SKILL.md) (17 rows), and its output is the same filled-in table; fix nothing yet, step 3 asks first. From tta 0.7, a row marked in the table's Build column gets its verdict from that build, when step 4 of SKILL.md says the build checks it: `build` when the test passed, a finding when it failed. Every row is a finding, confirmed clean, or `build`.

Done when every checklist row has one of the three verdicts.

## 3. Report and fix

Show the findings grouped by severity, each with a file reference and the fix (the stage steps in [existing-project.md](existing-project.md) for a Receiver). Ask which to fix. Apply the approved fixes, then run `./mvnw verify` again. Done when the approved fixes are applied and the build is green.
