#!/usr/bin/env bash
# The playwright Technique on a changed project: the specs follow the renamed label, the user's edits
# survive, all green in npm test (already run). Nothing committed. In app-server only PlaywrightConventionsTest is new.
. "$TESTS_DIR/common/checks.sh"
. "$TESTS_DIR/playwright/common-check.sh"
t=e2e-playwright/tests
for f in restaurant.ts reservation.spec.ts error-banner.spec.ts; do
  has $t/$f 'getByLabel\("Guests"' "$f does not use the renamed Guests label"
  lacks $t/$f 'getByLabel\("Persons"' "$f still uses the Persons label"
done
has $t/language.spec.ts 'getByLabel\("Personen"' "language.spec.ts lost the German label, which was not renamed"
has app-server/pom.xml 'quarkus-smallrye-health' "the health dependency is gone"
has README.md '^## Operations' "the README lost the user's section"
conv=app-server/src/test/java/org/acme/shop/devsupport/PlaywrightConventionsTest.java
[ -f $conv ] || fail "PlaywrightConventionsTest is missing"
unchanged core inbound-http-jsonapi inbound-http-json-vm app-server ":(exclude)$conv"
finish
