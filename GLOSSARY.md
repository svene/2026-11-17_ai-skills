# Glossary

The Triptych architecture, its Technologies and its Techniques are defined in the [tta repo](https://github.com/svene/2026-12-06_tta/blob/main/GLOSSARY.md). This glossary repeats the terms the skills rely on and adds the skills' own.

**Technique**: A way of building software that a TTA project may adopt, chosen over alternatives (validation by "parse, don't validate", htmx + Hono, end-to-end testing). The Triptych architecture is the umbrella every Technique fits into, not a Technique itself. Defined in [tta's glossary](https://github.com/svene/2026-12-06_tta/blob/main/GLOSSARY.md#the-architecture).
_Avoid_: Technology (for a way of building)

**Technology**: What an adapter's wire looks like (Kafka, HTTP with a JSON API, HTTP with JSON view models). Adopting one adds a Technology module. Defined in [tta's glossary](https://github.com/svene/2026-12-06_tta/blob/main/GLOSSARY.md#the-architecture).
_Avoid_: Technique (for a product or protocol)

**Technique skill**: A skill that adds one Technology or Technique to a project made by tta, keeping the user's changes, and keeps it there (Technique Conformance Check). It never creates a project and never holds its code: the code comes from tta through ttaw.
_Avoid_: scaffold (as a separate mode)

**tta (tta Scaffolder)**: The generator that creates a Quarkus multi-module project in the Triptych architecture with the chosen Technologies and Techniques. It holds the templates, the single source of their code. The skills support only projects made by tta 0.6.0 or later.

**ttaw**: The tta wrapper script in a generated project's root. `./ttaw diff --add <technique>` prints, as a git diff, what tta would have generated for this project's Choices plus that Technology or Technique; `--target` keeps the rendered tree.

**Reference render**: What tta generates for a project's current Choices, `./ttaw <new dir> --choices .tta-scaffolder.properties --non-interactive`. The reference of every Technique Conformance Check, and how a skill sees what the user changed. Not a file's first version in git history: that is wrong after a Technology or Technique was added later or the history was squashed.

**Choices file**: `.tta-scaffolder.properties` in a generated project's root: the tta version, group ID, artifact ID, package, the HTML UI (`ui=`, one of `none`, `htmx-hono`, `hono-in-front`, `hono-behind`, `jablona`) and one `true`/`false` key for each other Technology or Technique. ttaw reads it, and a Technique skill updates it when it adds a Technique.

**Source repo**: An example repository from which a Technology or Technique is extracted. Its business domain (e.g. the supermarket) is illustrative only and never part of a skill.

**Provenance note**: The record, kept with a skill, of which Source repo(s) and commit(s) it was derived from.

**Triptych architecture** (TTA): The author's variant of hexagonal architecture, and the umbrella for every Technology and Technique. Defined in the tta repo: [README.md](https://github.com/svene/2026-12-06_tta/blob/main/README.md) and [docs/architecture/README.md](https://github.com/svene/2026-12-06_tta/blob/main/docs/architecture/README.md). The triptych skill applies and checks it.

**Technology module**: A module of a Triptych architecture project that holds the adapters for one direction (inbound or outbound) and one technology, e.g. Kafka consumers or a Postgres store. A module is added when a technology is added, never when a feature is added.

**Hand-written validation**: Validation written as code in the Receiver, one `if` and message per rule, that produces no domain value. What a project has without the validation Technique, which the validation skill replaces. Defined in [tta's glossary](https://github.com/svene/2026-12-06_tta/blob/main/GLOSSARY.md#validation).
_Avoid_: basic validation, manual validation, no validation (every project validates)

**Library module**: A module `lib-<technology>` for a project's own code that several Technology modules of one Technology share, in cross slices only. Defined in [tta's glossary](https://github.com/svene/2026-12-06_tta/blob/main/GLOSSARY.md#structure).
_Avoid_: Shared library (a released artifact such as `tta-http`, the same for every project)

**Technique Conformance Check**: Applying a Technique skill to a project that already uses its Technology or Technique, to find where the project deviates from it.
_Avoid_: audit (reserved for audit logging)

**Skill test**: A test, kept in this repo next to the skills, that checks a Technique skill works the way a unit test checks code: the skill is run against a throwaway project and the resulting project is verified by its own tests (e.g. browser tests). It applies the skill to a Fixture project standing in for a user's project.
_Avoid_: eval (reserved for whatever tooling ends up running skill tests)

**Fixture project**: The throwaway project an apply Skill test starts from, standing in for an existing project (a project generated by tta, plus user edits). Generated fresh for each run, never kept.
