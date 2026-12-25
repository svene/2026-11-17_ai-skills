# Skill tests

Unit-test-like checks for the skills in `../skills/`, run on demand only (no CI). A test builds a throwaway project, applies a skill, then lets the project's own tests judge the result. Terms (Skill test, Fixture project) are defined in `../../../GLOSSARY.md`.

**Status:** every `apply/` case builds its Fixture project with tta (the version in `versions.env`). Most start from the acceptance scenario, `common/user-edits.sh` on a generated project: a customer slice with a JSON API, a max-20 rule in `ReservationReceiver.validate()`, a health dependency and a README section. A skill passes when it adds its Technique and keeps all of that. The skills have no `fresh/` tests: tta's own tests cover a freshly generated project. Only the self-test has any.

## Prerequisites

- Java 25: the generated projects support no other version.
- JBang, git and `jq`. Some cases need more (`REQUIRES` in their `config`): Docker for Kafka, a system Node with `npm` for Playwright.
- tta-libs 0.8.0, which the projects of tta 2.3.0 use, in the local Maven repository. It is not on Maven Central before January 2027 ([tta-libs#13](https://github.com/svene/2026-12-18_tta-libs/issues/13)); until then, clone [tta-libs](https://github.com/svene/2026-12-18_tta-libs) at `v0.8.0` and run `mvn install -DskipTests` there. Without it, every case built by tta fails.

## Running

```sh
bin/run                                        # every fresh test (no LLM, free; only the self-test has any)
bin/run --all-apply                            # every fresh and every apply test (costs tokens)
bin/run <skill> [fresh|apply] [<case>]         # one skill / kind / case
bin/run <skill> apply <case> --manual          # prepare the project, print steps for a human run
bin/run <skill> verify <project-dir> [<case>]  # judge a human's run exactly like an automated one
```

Options: `--model <alias>` overrides the model, `--keep` keeps the run dir even on a pass.

Playwright cases run one at a time per machine (a lock in `$TMPDIR`, where `flock` exists). A Playwright case is the playwright skill's, or one whose setup says `tta … playwright`, or one whose fixture has an `e2e*/` folder. Their e2e suites use fixed ports: the jar on 8089, or dev mode on 8080 in a kafka project, which reuses a server that is already running. Two at once would clash or test each other's server. The lock is held for the whole case, including the agent's own `npm test`, and a second Playwright case waits for it. Other cases run in parallel: since tta 0.6.2, generated projects run their Quarkus tests on a free port.

Each case prints one line, `PASS|FAIL|SKIP <skill> <kind>/<case> total_cost_usd=… num_turns=… denials=…`, and the exit code is non-zero if any case failed. Every run happens in a fresh `mktemp -d` outside the repo. It is deleted on a pass and kept on a failure or with `--keep`, and holds `log.txt`, the `claude` transcript (`claude.jsonl`) and the final reply (`result.txt`).

## Two kinds of test

- **fresh** (no LLM): the `setup` chain runs bundled scripts on a new project, then the project is verified. No skill has bundled scripts now; only the self-test uses this kind.
- **apply** (LLM): `setup` builds a Fixture project, `claude -p` runs `prompt.md` against it, then it is verified.

## Layout

```
skill-tests/
  bin/run
  versions.env                  # TTA_VERSION: the tta release that generates the Fixture projects
  common/                       # shared by the cases: user-edits.sh (a setup step), checks.sh (sourced by check.sh)
  <skill>/
    fresh/<case>/  setup  [fixture/] [fixture-remove] [config] [verify/] [verify-fails/]
    apply/<case>/  setup  [fixture/] [fixture-remove] [config] [verify/] [verify-fails/]  prompt.md  [expect-result]
  selftest/                     # the harness's own tests (see below)
```

| File | Meaning |
|---|---|
| `setup` | One step per line, `#` starts a comment. `tta [<technique>…]` generates the project with tta `$TTA_VERSION` (non-interactive, `org.acme:shop`, package `org.acme.shop`) with exactly the Technologies and Techniques named, by their `./ttaw diff --add` names: at most one HTML UI (`htmx-hono`, `hono-in-front`, `hono-behind`, `jablona`; passed as `--ui`), `kafka`, `avro` (turns Kafka on), `validation`, `openapi`, `playwright` (needs an HTML UI). tta commits each step itself. `common/<script> [args…]` runs `common/<script> <project-dir> [args…]`. `./<script> [args…]` runs an executable script of the case directory, for a user edit only this case needs. `<skill>[/<script>] [args…]` runs `skills/<skill>/scripts/<script>` (default `run.sh`); only the self-test uses it. With neither `setup` nor `fixture/`, the project is an empty directory without a git repo (fixture type `none`), for a skill that creates the project itself. |
| `fixture/` | Copied over the project after `setup`, e.g. a REST resource that makes a Fixture project "existing". The project is then committed. |
| `fixture-remove` | Paths, one per line and relative to the project, deleted after the `fixture/` overlay, e.g. to take away what a setup script added. A missing path fails the setup. `#` starts a comment. |
| `config` | Shell variables: `MODEL` (default `sonnet`), `MAX_BUDGET_USD` (`0.50`), `MAX_TURNS` (`30`), `REQUIRES` (space-separated commands; `docker` must also be running), `TTA_VERSION` (the tta release for this case's `tta` setup lines, instead of `versions.env`'s; 2.0.0 or later, because the runner passes `--ui`). If a requirement is missing, the case is skipped. |
| `verify/` | Copied into the project. Then `./mvnw verify` (or `mvn`) runs if there is a `pom.xml`, each `e2e*/` folder with a `package.json` runs `npm test` (after `npx playwright install chromium`), and `verify/check.sh` runs in the project dir if present, with `TESTS_DIR` set so it can source `common/checks.sh` (`no_commit`, `no_leftovers`, `choice`, `ran`, `unchanged`, `has`, `lacks`, `finish`). Everything must pass. |
| `verify-fails/<name>/` | A planted violation. After verify passes, each one is copied in on its own, and verification must then **fail**. An optional `expect` file holds regexes the failing log must match, so the failure has the right cause. |
| `prompt.md` | The headless prompt. A human pastes the same prompt in `--manual` mode. |
| `expect-result` | Regexes (one per line, case-insensitive) that Claude's final reply must match, for cases judged on what the model reports (e.g. a Technique Conformance Check). A line `rows <N>` instead requires a table line `| <k> | … | clean`, `… | finding` or `… | build` for every row k from 1 to N, so a check that skips a row fails. |

## Script contract

A `setup` step `<skill>[/<script>]` runs `skills/<skill>/scripts/<script>` (default `run.sh`) as `<script> <project-dir> [args…]`. The tta skills ship no scripts (the code comes from tta), so this is used by the self-test only. A script must need nothing beyond bash, a JDK and the tools the project itself uses.

## How apply runs `claude`

- `claude -p --plugin-dir <plugin> --model … --max-budget-usd … --max-turns … --permission-mode acceptEdits --output-format stream-json`.
- With `ANTHROPIC_API_KEY` set, it adds `--bare`. Otherwise (OAuth) it adds `--setting-sources project --strict-mcp-config`, so your installed `tta@skills-dir` copy is not loaded alongside the repo's.
- The allow-list is `Read Edit Write Glob Grep Skill Bash(mvn:*) Bash(./mvnw:*) Bash(npm:*) Bash(npx:*) Bash(git:*) Bash(ls:*) Bash(cat:*) Bash(head:*) Bash(tail:*) Bash(find:*) Bash(grep:*) Bash(wc:*) Bash(diff:*) Bash(mkdir:*) Bash(cp:*) Bash(rm -rf target/tta:*) Bash(./ttaw:*)` plus the plugin's own scripts (`Bash(<plugin>/skills/*)`). `./ttaw` is how every skill gets its reference patch, and `rm -rf target/tta…` clears the skills' scratch dir inside the project. The other shell commands are there because agents reach for them out of habit, so denying them says nothing about the skill. Permissions are never bypassed.
- The case fails on an error or a budget or turn cap. **Permission denials are a warning**, not a failure: they are printed (`WARN permission denials …`) and counted as `denials=N` on the result line, and the case is judged on verify alone. Agents recover from a denied command with another tool. A rising count is still a signal that a skill steers the agent towards commands it cannot run.
- The LLM never writes the tests that judge it: `verify/` is copied in after the run.

## Self-test

`selftest/run [--all-apply]` runs `bin/run` against a test-only plugin (`selftest/plugin`, skill `harness-probe`). Its cases cover the setup chain, a case-local `./<script>` setup step, the fixture overlay, `fixture-remove`, `check.sh`, `verify-fails` with `expect`, a `REQUIRES` skip, and one Haiku apply run with `expect-result` (about $0.003).
