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
has README.md '2026-12-06_tta/blob/main/docs/architecture/README\.md' "README lacks the link to tta's docs/architecture/README.md"
has README.md '2026-12-06_tta/blob/main/docs/architecture/coming-from-hexagonal\.md' "README lacks the link to tta's coming-from-hexagonal.md"
has README.md '^## Operations$' "the user's Operations section is gone"
unchanged core inbound-http-jsonapi app-server/pom.xml app-server/src/test/java/org/acme/shop/feature app-server/src/test/java/org/acme/shop/ops
no_commit
no_leftovers
ran app-server ArchitectureTest QuarkusConventionsTest CustomerReceiverTest HealthTest
finish
