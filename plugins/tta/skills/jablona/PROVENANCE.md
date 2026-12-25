# Provenance

The Technique is defined in the tta repo, [docs/techniques/jablona/README.md](https://github.com/svene/2026-12-06_tta/blob/main/docs/techniques/jablona/README.md), and with Quarkus in [quarkus.md](https://github.com/svene/2026-12-06_tta/blob/main/docs/techniques/jablona/quarkus.md) beside it: the rules and the background live there. The code lives in the tta Scaffolder's templates (`--ui jablona`, since 2.0.0); this skill only applies them (`./ttaw diff`) and checks them. The template engine is [Jablona](https://github.com/svene/jablona).

No Source repo: the Technique was designed in the tta repo ([ADR 0013](https://github.com/svene/2026-12-06_tta/blob/main/docs/adr/0013-jablona.md); prototype of 2026-12-23).

Written for tta 2.1.0 ([tta#8](https://github.com/svene/2026-12-06_tta/issues/8), section 9). From generated projects, not from the docs:
- which rows no test covers: deviations were planted in a generated project, and the build stayed green;
- the `406` for an Action with `@Produces(APPLICATION_JSON)`, seen on the packaged app;
- the two asset versions that fail `HtmlRenderTest` without `clean` (before 2.4, with `ui-browser`).

Updated for tta 2.4.2 (the scaffolder's PR #138, issues #139 and #140) from its templates and a generated project.

`references/add-page.md` and `references/openapi.md` were written by comparing generated projects; no skill test covers them.
