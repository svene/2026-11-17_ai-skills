# tta skills

My own Claude Code skills for projects made by the **tta Scaffolder**. The repo holds one Claude Code plugin, `tta` (in `plugins/tta/`), published through a one-entry marketplace, `svenemarket`. Terms are defined in [GLOSSARY.md](GLOSSARY.md).

tta generates a Quarkus multi-module project in the Triptych architecture (TTA) with the chosen Technologies (such as Kafka) and Techniques (such as validation), and records those Choices in `.tta-scaffolder.properties`. The skills take over from there: they add a Technology or Technique to a project the user has already changed, and keep it in the project as it grows. The [tta repo](https://github.com/svene/2026-12-06_tta/blob/main/README.md) defines TTA, its Technologies and its Techniques, with the rules and the background; the skills keep how to apply and how to check them.

## Using the skills

Invoke a skill as `/tta:<skill>`, or simply ask for what you want ("add Kafka", "add Playwright tests", "add a customer feature"), and Claude picks the matching skill.

| Skill | Adds | Once applied |
|---|---|---|
| `triptych` | a feature slice, or a Technology module | conformance check |
| `kafka` | `inbound-kafka`, `outbound-kafka`, the `order` slice's round trip, a dead-letter topic | conformance check; another message |
| `htmx-hono` | `inbound-http-json-vm` with the pages Restaurant, Tables and Kitchen, a Menu and a push channel | conformance check; a page or component |
| `hono-in-front` | `inbound-http-json-vm` with the same pages, and `ui-hono`, a Hono server in front of Quarkus that renders them; a Kubernetes example | conformance check; a page or component |
| `hono-behind` | `inbound-http-json-vm` with the same pages, and `ui-hono`, a Hono server behind Quarkus that renders them; a Kubernetes example | conformance check; a page or component |
| `jablona` | `inbound-http-json-vm` with the same pages, rendered in Quarkus by templates written in Java, and `ui-browser` for the browser code | conformance check; a page or component |
| `validation` | "parse, don't validate" on the domain values, an ArchUnit rule | conformance check; converts your own endpoints in stages |
| `openapi` | a hand-written OpenAPI spec per inbound HTTP module, generated Contracts, a Contract test, a breaking-change check | conformance check; puts your own endpoints into the spec |
| `playwright` | `e2e-playwright/` with specs for the generated pages and flows (needs an HTML UI) | conformance check; a spec for a page or flow |

Adding a Technology or Technique runs the same six steps in every skill:

1. **Precondition:** the project root has `./ttaw` and `.tta-scaffolder.properties` (tta 0.6.0 or later). Other projects are not supported: generate one with tta and move your code into it.
2. **Reference patch:** `./ttaw diff --add <technique> --target target/tta/render` renders what tta would have generated with it for exactly this project's Choices, as a git diff. `target/tta/` is git-ignored scratch inside the project; the skills write nothing outside it.
3. **Apply with judgment:** the skill applies the patch to your code, and does what a patch can't: it follows files you renamed or deleted, moves your own rules where the Technique wants them (with validation, a check in a Receiver becomes a constraint on the domain value), fixes generated test data that clashes with your rules, and keeps your sections in shared files like the README.
4. **Check conformance:** the skill marks each row of its conformance checklist as finding or clean, compared with the reference render. It fixes findings in what it changed itself and reports findings in your own code. In a project from tta 0.7 or later, `./mvnw verify` checks many rows itself (the `*ConventionsTest` classes), and the skill marks those rows `build`.
5. **Verify:** `./mvnw verify`, which also checks the fixes from step 4.
6. **Report:** the checklist row by row, what was added, what was adapted, and every behaviour change (for example, a rule that now applies to the htmx form too).

No skill commits; the changes are left for you to review as one diff.

A **conformance check** means running the skill on a project that already uses its Technology or Technique. It reports where the project deviates from it. The reference is what tta generates for the project's current Choices: `./ttaw target/tta/check --choices .tta-scaffolder.properties --non-interactive`.

Prerequisites:
- Java 25, and JBang for `./ttaw`.
- Linux or macOS: `./ttaw` is a POSIX shell script.
- Docker, when the project uses Kafka, because the tests use a Dev Services broker.
- A system Node with `npm`, for Playwright only. The builds of the HTML UIs download their own Node through Maven; running the Hono server of hono-in-front or hono-behind outside the build needs a system Node too.

Each skill's `SKILL.md` describes how to apply and check its Technology or Technique, and links to its definition in the [tta repo](https://github.com/svene/2026-12-06_tta/blob/main/docs).

## Layout

- `.claude-plugin/marketplace.json`: the `svenemarket` marketplace, with one entry (`source: "./plugins/tta"`).
- `plugins/tta/.claude-plugin/plugin.json`: the plugin manifest. It has no `version`; the commit SHA is the version.
- `plugins/tta/skills/<name>/SKILL.md`: one self-contained folder per skill. The code comes from tta, never from the skill.
- `plugins/tta/skill-tests/`: the skill tests; [plugins/tta/skill-tests/README.md](plugins/tta/skill-tests/README.md) explains how to run them.

## Install (personal, one machine)

The plugin is installed as a skills-dir plugin through two symlinks, so it loads in place. Edits, new skills and `git pull` take effect in the next session, or after `/reload-plugins`; no commit or reinstall is needed:

```sh
mkdir -p ~/src && ln -s "$PWD/plugins/tta" ~/src/tta
ln -s ~/src/tta ~/.claude/skills/tta
```

`claude plugin list` then shows `tta@skills-dir`. Skills are invoked as `/tta:<skill>`; the bare name usually works too. If the clone moves, repoint `~/src/tta`.

Don't install it through the local `svenemarket` marketplace: `claude plugin install` copies the working tree into `~/.claude/plugins/cache/`, keyed by commit, so changes would need a commit plus `claude plugin update`.

## Testing a branch

`claude --plugin-dir <worktree>/plugins/tta` loads a worktree's copy of the plugin in place of the installed one for that session.

## Other machines

As a fallback, add the GitHub repo as a marketplace: `claude plugin marketplace add svene/2026-11-17_ai-skills`. This uses a cached copy, so updates need `claude plugin update tta@svenemarket`.
