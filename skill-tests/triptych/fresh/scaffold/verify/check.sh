#!/usr/bin/env bash
# Structure of a fresh Triptych project; mvn verify (already run) proves the rules, the HTTP slice and the boot.
set -euo pipefail

p=org/acme/demoapp
for f in core/pom.xml inbound-http-jsonapi/pom.xml \
         core/src/main/java/$p/feature/example/ExampleHandler.java \
         core/src/main/java/$p/feature/example/Example.java \
         inbound-http-jsonapi/src/main/java/$p/feature/example/ExampleReceiver.java \
         inbound-http-jsonapi/src/main/java/$p/cross/jsonapi/ViolationJson.java \
         inbound-http-jsonapi/src/main/java/$p/cross/jsonapi/BadRequest.java \
         app-server/src/test/java/$p/feature/example/ExampleReceiverTest.java \
         app-server/src/test/java/$p/devsupport/TriptychArchitecture.java \
         app-server/src/test/java/$p/devsupport/TriptychArchitectureConfig.java \
         app-server/src/test/java/$p/devsupport/ArchitectureTest.java \
         app-server/src/test/java/$p/devsupport/QuarkusConventionsTest.java \
         app-server/src/test/resources/archunit.properties; do
  [ -e "$f" ] || { echo "missing $f"; exit 1; }
done
# The example slice has the same shape as after the validation skill: a record for the Handler, the same log lines.
e=core/src/main/java/$p/feature/example
grep -q 'public record Example(String name, int count)' $e/Example.java || { echo "Example is not the plain record"; exit 1; }
grep -q 'public String accept(Example example)' $e/ExampleHandler.java || { echo "ExampleHandler.accept does not take an Example"; exit 1; }
grep -q 'EXAMPLE_PROCESSING' $e/ExampleHandler.java || { echo "no EXAMPLE_PROCESSING"; exit 1; }
for l in EXAMPLE_RECEIVED EXAMPLE_INVALID; do
  grep -q "$l" inbound-http-jsonapi/src/main/java/$p/feature/example/ExampleReceiver.java || { echo "no $l"; exit 1; }
done
grep -q 'BadRequest.of(LOG, "EXAMPLE_INVALID"' inbound-http-jsonapi/src/main/java/$p/feature/example/ExampleReceiver.java \
  || { echo "receiver does not answer 400 via BadRequest.of"; exit 1; }
grep -q 'Tests run: 7, Failures: 0, Errors: 0' app-server/target/surefire-reports/*ExampleReceiverTest.txt \
  || { echo "ExampleReceiverTest did not run its 7 tests"; exit 1; }
grep -q '^archRule.failOnEmptyShould=true$' app-server/src/test/resources/archunit.properties
[ "$(grep -c '<module>' pom.xml)" -eq 3 ] || { echo "expected modules core, inbound-http-jsonapi, app-server"; exit 1; }
! grep -q 'jandex-maven-plugin' pom.xml || { echo "jandex plugin still present"; exit 1; }
for m in core inbound-http-jsonapi; do test -f $m/src/main/resources/META-INF/beans.xml || { echo "no beans.xml in $m"; exit 1; }; done
! grep -rq '@[A-Z_]*@' pom.xml core inbound-http-jsonapi app-server/src README.md || { echo "unfilled placeholder"; exit 1; }
grep -q '^## Architecture$' README.md || { echo "README has no Architecture section"; exit 1; }
grep -q 'quarkus-hexagon-demo-mm-per-tech/blob/[0-9a-f]\{40\}/concepts.md' README.md || { echo "README lacks the concepts.md permalink"; exit 1; }
grep -q 'triptych-architecture-demo-sm/blob/[0-9a-f]\{40\}/readme.md#L7-L11' README.md || { echo "README lacks the naming permalink"; exit 1; }
# The skill never commits: only the Bare commit and the runner's own snapshots.
! git log --format=%s | grep -qiv '^\(Bare project\|skilltest:\)' || { echo "unexpected commit"; exit 1; }
for t in ArchitectureTest QuarkusConventionsTest ExampleReceiverTest; do
  grep -q 'Tests run: [1-9].*Failures: 0, Errors: 0' app-server/target/surefire-reports/*"$t".txt || { echo "$t did not run"; exit 1; }
done
