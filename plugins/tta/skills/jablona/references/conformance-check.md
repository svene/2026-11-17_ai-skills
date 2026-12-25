# Jablona conformance check

For a tta project with `ui=jablona`. Find every deviation, fix only what the user approves, and never commit. The reference for every comparison below is the reference render: what tta generates for this project's current Choices, `./ttaw target/tta/check --choices .tta-scaffolder.properties --non-interactive`, after `rm -rf target/tta/check` (tta refuses a non-empty directory; `target/` is git-ignored) (ignore its `.git`; it needs git `user.name` and `user.email`).

## 1. Build

Run `./mvnw clean verify`, before rendering the reference, which `clean` would delete. `clean` matters before tta 2.4: a bundle left from an earlier build fails `HtmlRenderTest` without being a finding. A red compiler or test is a finding in itself; read its errors before walking the checklist. Done when the build result is recorded.

A green build does not look at what a template reads (row 10), at `@Produces` on most Actions (row 6), or at the push channel's browser code (row 20).

## 2. Collect findings

Walk the checklist over `inbound-http-json-vm`, its `assets/` included, and `application.properties`. The checklist is the table in step 4 of [SKILL.md](../SKILL.md) (24 rows; with `openapi=true`, some read as in [openapi.md](openapi.md#the-checklist)), and its output is the same filled-in table; fix nothing yet, step 3 asks first. A row marked in the table's Build column gets its verdict from that build: `build` when the test passed, a finding when it failed or is `@Disabled`.

With `assets=inbound-http-json-vm/src/main/resources/META-INF/resources/assets`, `diff -r $assets target/tta/check/$assets` finds what rows 18 and 20 ask for (before tta 2.4: `diff -r -x node_modules -x node -x dist ui-browser target/tta/check/ui-browser`): every difference is a change by the user, which is a finding or on purpose. Do the same for `cross/htmlrender/infra`, `Shell.jablona` included (rows 12, 13, 16 and 17), and for `application.properties`. The templates, Receivers and view models of the feature slices have to be read, each one: rows 1, 2, 6, 10, 11, 19, 21 and 22.

Done when every checklist row is marked either finding or clean, or `build`; each finding names its file and line.

## 3. Report and fix

Show the findings grouped by severity, each with a file reference and the fix. Ask which to fix.

- In `cross.htmlrender.infra` and the scripts, the fix is the generated version of that piece.
- What a template reads by itself moves into its view model, built in the `*UiReceiver`.
- A literal text becomes a Message code in every language file.
- For a mismatched verb, the Java annotation is the source of truth unless the user says otherwise.
- An access rule is the user's decision: propose it, and say who can read the data today.

Apply the approved fixes, then run `./mvnw clean verify` again. Done when the approved fixes are applied and the build is green.
