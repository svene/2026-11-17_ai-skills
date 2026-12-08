# A new Technology module

The generic rules for a Technology module: `inbound-<tech>` or `outbound-<tech>`, the adapters for one direction and one technology. tta's templates hold the code of every module it knows; the per-technology skills apply them with `./ttaw diff`. Use these rules for a technology tta has no flag for yet, and to judge a module in the conformance check. If the project already has a module for that direction and technology, add the adapter there instead.

## Rules

1. **Confirm.** Show `<module> in <dir>: extensions <…>, <Name>Receiver|Service in feature.<x>` and wait for a yes. Pick the feature it serves with the user.
2. **Module pom.** Like `core/pom.xml`: the same parent, `<artifactId><module></artifactId>`, a dependency on `core` (`${project.groupId}`, version from dependency management), and the technology's Quarkus extensions. Add `src/main/resources/META-INF/beans.xml`, a copy of `core`'s, so Quarkus discovers the module's beans. Don't add `jandex-maven-plugin`: an index left over from a Maven build goes stale after an IDE rebuild.
3. **Wire it** in the parent pom, each entry next to its siblings: `<module>` before `app-server`, a dependency-management entry with `${project.groupId}` / `${project.version}`, and any version property. Then add the module as a dependency of `app-server`.
4. **Adapter** under `<root>.feature.<x>` (or `cross.<y>`):
   - inbound: a `*Receiver` that injects the feature's Handler. The technology's own Wire types (the types it reads untrusted input into, e.g. a generated message class) stay in this module; the Receiver maps them to domain values before it calls the Handler.
   - outbound: first the `*SPI` in `core`, then a `*Service` implementing it, then a Handler method that uses the SPI.
5. **Config** in `app-server/src/main/resources/application.properties`. Where Dev Services provides the backing service, leave its URL unset and say so in a comment.
6. **Test.** A `@QuarkusTest` in `app-server` that drives the adapter through the technology itself. Technologies backed by Dev Services need Docker; say so. Plain unit tests in the module only for logic beyond translating the call.
7. **Verify.** `./mvnw verify`, green including `ArchitectureTest` and `QuarkusConventionsTest`.
8. **Report** the module, the wiring, the adapter, the config keys, and any Docker requirement. Suggest that the technology goes to tta as a flag, so the next project gets it from there.
