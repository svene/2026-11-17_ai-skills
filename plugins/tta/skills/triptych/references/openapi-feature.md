# A feature slice with OpenAPI

For a project with `openapi=true` (the [openapi skill](../../openapi/SKILL.md) adds and checks the Technique; an endpoint that exists already goes into the spec with its [own-endpoints.md](../../openapi/references/own-endpoints.md)). The spec is written first, the build generates one `<Tag>Contract` interface per tag, and the Receiver implements it. Each feature's Contracts go into its own feature slice, next to the Receiver ([ADR 0008](https://github.com/svene/2026-12-06_tta/blob/main/docs/adr/0008-contracts-in-their-feature-slice.md), [the generator](https://github.com/svene/2026-12-06_tta/blob/main/docs/techniques/openapi/quarkus.md#the-generator)). So a new feature changes the pom of every HTTP module that serves it.

Do this in each such module (`inbound-http-jsonapi`, `inbound-http-json-vm`), with its `reservation` entries as the pattern:

1. **Spec**, `src/main/openapi/<module>.yaml`: the feature's tag (`<X>`; for the view models `<X>Ui` and `<X>Action`), its paths with every response the Receiver can give, and its schemas. A request schema needs an `example`.
2. **Pom**, the `openapi-generator-maven-plugin`:
   - one execution for the feature, next to the others. It sets only the tags and the slice; everything else stays at plugin level:
     ```xml
     <execution>
       <id>contracts-<x></id>
       <goals>
         <goal>generate</goal>
       </goals>
       <configuration>
         <apisToGenerate><X></apisToGenerate>
         <apiPackage><root>.feature.<x></apiPackage>
       </configuration>
     </execution>
     ```
     Several tags are comma-separated: `<X>Ui,<X>Action`.
   - in the plugin-level `schemaMappings`, one entry per schema an operation names directly, to its record's full name. A Business rule's problem schema maps to `io.github.svene.tta.http.ProblemDetail`.
3. **Records**: hand-written, in the feature slice, one per schema, with the schema's name and properties. In a request body the numbers and booleans are `String`.
4. **Receiver**: `implements <X>Contract`, with no `@Path`, verb or media type of its own. The unreadable-body mappers stay on it.
5. **Tests** in `app-server`: every documented response needs a test that produces it, or `ContractCoverageTest` fails. A test that sends what the spec forbids is `@InvalidInput`.

The generator reports neither a forgotten execution nor a misspelled tag. The compile then fails, because the Receiver cannot find `<X>Contract`: check `apisToGenerate` against the spec's tag first.

A Receiver in a `cross` slice works the same way, with `apiPackage` naming that cross slice.
