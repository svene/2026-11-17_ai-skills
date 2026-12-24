# Provenance

The Technique is defined in the tta repo, [docs/techniques/hono-in-front/README.md](https://github.com/svene/2026-12-06_tta/blob/main/docs/techniques/hono-in-front/README.md), and with Quarkus in [docs/technologies/hono-quarkus/README.md](https://github.com/svene/2026-12-06_tta/blob/main/docs/technologies/hono-quarkus/README.md): the rules and the background live there. The code lives in the tta Scaffolder's `hono-in-front` templates (since 0.12.0); this skill only applies them (`./ttaw diff`) and checks them.

No Source repo: the Technique was designed in the tta repo ([ADR 0006](https://github.com/svene/2026-12-06_tta/blob/main/docs/adr/0006-hono-in-front.md); prototype of 2026-12-10). The templates and the Quarkus side are shared with htmx-hono, whose [PROVENANCE.md](../htmx-hono/PROVENANCE.md) says where they came from.

Written for tta 2.1.0 ([tta#8](https://github.com/svene/2026-12-06_tta/issues/8), section 8). From generated projects and from applying the patch to a project with user edits, not from the docs: the duplicate `quarkus-smallrye-health`, and which rows no test covers. The versions in brackets in the checklist come from the Scaffolder's git history.

`references/add-page.md` and `references/openapi.md` were written by comparing generated projects; no skill test covers them. The Kubernetes example is checked by reading only; tta tried it on k3d.
