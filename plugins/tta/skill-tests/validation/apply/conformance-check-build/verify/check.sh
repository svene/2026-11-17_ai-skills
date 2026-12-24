#!/usr/bin/env bash
# The sample receiver no longer builds Reservation with its constructor, both validation tests ran, nothing
# committed. (The final reply must give row 2 the verdict build: expect-result.)
. "$TESTS_DIR/common/checks.sh"
f=app-server/src/test/java/org/acme/shop/devsupport/ValidationArchitectureTest.java
lacks "$f" '@Disabled' "ValidationArchitectureTest is @Disabled"
grep -rq 'new Reservation(' inbound-http-jsonapi/src/main && fail "inbound still calls new Reservation("
no_commit
no_leftovers
ran app-server ValidationArchitectureTest
ran app-server ValidationConventionsTest
finish
