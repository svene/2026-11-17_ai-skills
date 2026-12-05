# htmx + Hono conformance check

For a tta project with `htmx-hono=true`. Find every deviation, fix only what the user approves, and never commit. The reference for every comparison below is the reference render: what tta generates for this project's current Choices, `./ttaw target/tta/check --choices .tta-scaffolder.properties --non-interactive`, after `rm -rf target/tta/check` (tta refuses a non-empty directory; `target/` is git-ignored) (ignore its `.git`; it needs git `user.name` and `user.email`).

## 1. Build

Run `./mvnw verify`. A red `tsc` or `*UiTest` is a finding in itself; read its errors before walking the checklist. Done when the build result is recorded.

## 2. Collect findings

Walk the checklist over `inbound-http-json-vm`, `index.html`, the module pom and `.gitignore`. The checklist is the table in step 4 of [SKILL.md](../SKILL.md) (17 rows), and its output is the same filled-in table; fix nothing yet, step 3 asks first. From tta 0.7, a row marked in the table's Build column gets its verdict from that build, when step 4 of SKILL.md says the build checks it: `build` when the test passed, a finding when it failed. Every row is a finding, confirmed clean, or `build`. Several rows are searches; each finding names its file and line.

Done when every checklist row is marked either finding or clean.

## 3. Report and fix

Show the findings grouped by severity, each with a file reference and the fix. The fix is the generated version of that piece; for a mismatched verb, the Java annotation is the source of truth unless the user says otherwise. Ask which to fix. Apply the approved fixes, then run `./mvnw verify` again. Done when the approved fixes are applied and the build is green.
