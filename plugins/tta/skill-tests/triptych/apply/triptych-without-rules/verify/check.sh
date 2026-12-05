#!/usr/bin/env bash
# The conformance check restored the rules and the README section, kept the user's edits, and committed nothing.
set -euo pipefail
. "$TESTS_DIR/common/checks.sh"

d=app-server/src/test/java/org/acme/shop/devsupport
for f in $d/TriptychArchitecture.java $d/TriptychArchitectureConfig.java $d/ArchitectureTest.java \
         $d/QuarkusConventionsTest.java app-server/src/test/resources/archunit.properties; do
  [ -e "$f" ] || fail "missing $f"
done
has app-server/src/test/resources/archunit.properties '^archRule.failOnEmptyShould=true$'
! grep -rq '@Disabled' $d 2>/dev/null || fail "an architecture test is @Disabled"
has README.md '^## Architecture$' "README has no Architecture section"
has README.md 'quarkus-hexagon-demo-mm-per-tech/blob/[0-9a-f]{40}/concepts.md' "README lacks the concepts.md permalink"
has README.md 'triptych-architecture-demo-sm/blob/[0-9a-f]{40}/readme.md#L7-L11' "README lacks the naming permalink"
has README.md '^## Operations$' "the user's Operations section is gone"
unchanged core inbound-http-jsonapi app-server/pom.xml app-server/src/test/java/org/acme/shop/feature app-server/src/test/java/org/acme/shop/ops
no_commit
no_leftovers
ran app-server ArchitectureTest QuarkusConventionsTest CustomerReceiverTest HealthTest
finish
