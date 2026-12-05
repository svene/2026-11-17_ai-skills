#!/usr/bin/env bash
# The rule is back and green, the sample receiver no longer builds Reservation with its constructor, nothing
# committed. (The final reply must name both findings: expect-result.)
. "$TESTS_DIR/common/checks.sh"
f=app-server/src/test/java/org/acme/shop/devsupport/ValidationArchitectureTest.java
has "$f" 'inbound_adapters_construct_domain_values_only_via_parse' "the rule is missing from ValidationArchitectureTest"
lacks "$f" '@Disabled' "ValidationArchitectureTest is @Disabled"
grep -rq 'new Reservation(' inbound-http-jsonapi/src/main && fail "inbound still calls new Reservation("
no_commit
no_leftovers
ran app-server ValidationArchitectureTest
finish
