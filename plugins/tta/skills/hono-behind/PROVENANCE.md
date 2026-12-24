# Provenance

The Technique is defined in the tta repo, [docs/techniques/hono-behind/README.md](https://github.com/svene/2026-12-06_tta/blob/main/docs/techniques/hono-behind/README.md), and with Quarkus in [quarkus.md](https://github.com/svene/2026-12-06_tta/blob/main/docs/techniques/hono-behind/quarkus.md) beside it: the rules and the background live there. The code lives in the tta Scaffolder's templates (`--hono-behind` since 1.16.1, `--ui hono-behind` since 2.0.0); this skill only applies them (`./ttaw diff`) and checks them.

No Source repo: the Technique was designed in the tta repo ([ADR 0012](https://github.com/svene/2026-12-06_tta/blob/main/docs/adr/0012-hono-behind.md); prototype of 2026-12-22). The templates and the Quarkus side are shared with htmx-hono, whose [PROVENANCE.md](../htmx-hono/PROVENANCE.md) says where they came from.

Written for tta 2.1.0 ([tta#8](https://github.com/svene/2026-12-06_tta/issues/8), section 10). From a generated project, not from the docs:
- rows no test covers: deviations for rows 5, 9, 11, 14, 15, 18, 21, 22, 23 and 26 were planted, and the build stayed green;
- on the packaged app: the `406` for an Action with `@Produces(APPLICATION_JSON)`, the year-long caching of the user's own static files, and what works without the Render server.

Two open Scaffolder issues touch this skill:
- [tta-scaffolder#129](https://github.com/svene/2026-11-29_tta-scaffolder/issues/129): `app/routes.ts` is a cross slice that uses every feature slice. Once it is fixed, row 11 loses its exception, and row 1, the slice bullet in step 3 and `references/add-page.md` follow the new route table.
- [tta-scaffolder#135](https://github.com/svene/2026-11-29_tta-scaffolder/issues/135): the year-long caching. Once it is fixed, the bullet "The user's own static files" in step 3, its line in the report of step 6, and `price-list` in the skill test `hono-behind/apply/existing` can go.

`references/add-page.md` and `references/openapi.md` were written by comparing generated projects; no skill test covers them. The Kubernetes example is checked by reading only; tta tried it on k3d.
