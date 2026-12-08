#!/usr/bin/env bash
# The playwright Technique on a changed project: the reservation spec follows the renamed label, the user's edits
# survive, all green in npm test (already run). Nothing committed. In app-server only PlaywrightConventionsTest is new.
. "$TESTS_DIR/common/checks.sh"
. "$TESTS_DIR/playwright/common-check.sh"
t=e2e-playwright/tests
has $t/reservation.spec.ts 'getByLabel\("Guests"\)' "reservation.spec.ts does not use the renamed Guests label"
lacks $t/reservation.spec.ts 'getByLabel\("Persons"\)' "reservation.spec.ts still uses the Persons label"
[ -e $t/order.spec.ts ] && fail "order.spec.ts without Kafka"
has app-server/pom.xml 'quarkus-smallrye-health' "the health dependency is gone"
has README.md '^## Operations' "the README lost the user's section"
conv=app-server/src/test/java/org/acme/shop/devsupport/PlaywrightConventionsTest.java
[ -f $conv ] || fail "PlaywrightConventionsTest is missing"
unchanged core inbound-http-jsonapi inbound-http-json-vm app-server ":(exclude)$conv"
finish
