# Provenance

The OpenAPI Technique is defined in the tta repo, [docs/techniques/openapi/README.md](https://github.com/svene/2026-12-06_tta/blob/main/docs/techniques/openapi/README.md): the rules and the background live there. The code lives in the tta Scaffolder's `openapi` templates (since 0.10.0); this skill only applies them (`./ttaw diff`) and checks them.

Unlike the older skills, this one has no Source repo: the Technique was designed in the tta repo ([ADR 0004](https://github.com/svene/2026-12-06_tta/blob/main/docs/adr/0004-spec-first-openapi.md), [ADR 0008](https://github.com/svene/2026-12-06_tta/blob/main/docs/adr/0008-contracts-in-their-feature-slice.md); prototypes of 2026-12).

Written for tta 2.1.0 ([tta#8](https://github.com/svene/2026-12-06_tta/issues/8), section 7). From applying the patch to projects with user edits, not from the docs:

- the failures and their meaning in `references/own-endpoints.md`;
- `git apply --3way` applies nothing at all when the user edited a file the patch deletes.

The recipes for the view models of hono-in-front, hono-behind and jablona come from comparing generated projects; no skill test covers them.
