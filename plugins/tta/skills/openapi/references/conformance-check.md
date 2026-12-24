# OpenAPI conformance check

For a tta project with `openapi=true`. Find every deviation, fix only what the user approves, and never commit. The reference for every comparison below is the reference render: what tta generates for this project's current Choices, `./ttaw target/tta/check --choices .tta-scaffolder.properties --non-interactive`, after `rm -rf target/tta/check` (tta refuses a non-empty directory; `target/` is git-ignored) (ignore its `.git`; it needs git `user.name` and `user.email`).

## 1. Build

Run `./mvnw verify`. A red Contract test is a finding in itself; the table in [own-endpoints.md](own-endpoints.md#json-api) says what each message means. Done when the build result is recorded.

A green build proves less than it seems: the Contract test sees only what the tests send, and rows 13 to 15 are ways to make it look away.

## 2. Collect findings

Walk the checklist over each `inbound-http-*` module (spec, pom, Receivers, records, `WireTypeStructureTest`), `app-server` (`cross.contract`, the other tests, `application.properties`), `bin/` and the CI configuration. The checklist is the table in step 4 of [SKILL.md](../SKILL.md) (17 rows), and its output is the same filled-in table; fix nothing yet, step 3 asks first. A row marked in the table's Build column gets its verdict from that build: `build` when the test passed, a finding when it failed or is `@Disabled`. Every row is a finding, confirmed clean, or `build`; each finding names its file and line.

For rows 5 and 7, take each operation of each spec in turn, and hold it against its Receiver method and the `validate()` or `parse()` behind it. tta's own operations are checked like the user's: a rule changed in the code since is what this row finds.

With `ui=htmx-hono`, `ui=hono-in-front` or `ui=jablona`, offer the conformance check of the skill of that name as well; it covers the templates.

Done when every checklist row is marked either finding or clean.

## 3. Report and fix

Show the findings grouped by severity, each with a file reference and the fix. Ask which to fix.

- Where the spec and the code differ, the spec is the source of truth for what callers were promised, but the difference may be a rule the user added on purpose. Say which side you would change and why. A narrower spec breaks callers: `bin/openapi-breaking` reports it.
- An endpoint missing in the spec: [own-endpoints.md](own-endpoints.md).
- For the Contract test, the generator settings and the breaking-change check, the fix is the generated version. Removing a wrong `@InvalidInput` or `NOT_WIRE_TYPES` entry can turn the build red: that is the finding it hid; fix it too.

Apply the approved fixes, then run `./mvnw verify` again. Done when the approved fixes are applied and the build is green.
