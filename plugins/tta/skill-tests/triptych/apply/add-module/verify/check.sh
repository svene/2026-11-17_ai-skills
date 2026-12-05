#!/usr/bin/env bash
# outbound-httpclient is wired in, its Service implements an SPI in core, the rules stay green, the user's edits
# are kept, nothing is committed.
set -euo pipefail
. "$TESTS_DIR/common/checks.sh"

p=org/acme/shop
[ -f outbound-httpclient/pom.xml ] || fail "missing outbound-httpclient/pom.xml"
has pom.xml '<module>outbound-httpclient</module>' "outbound-httpclient not in the parent's modules"
has app-server/pom.xml '<artifactId>outbound-httpclient</artifactId>' "app-server does not depend on outbound-httpclient"
has outbound-httpclient/pom.xml '<artifactId>core</artifactId>' "outbound-httpclient does not depend on core"
[ -f outbound-httpclient/src/main/resources/META-INF/beans.xml ] || fail "outbound-httpclient has no beans.xml"
ls core/src/main/java/$p/feature/*/*SPI.java >/dev/null 2>&1 || fail "no SPI in core"
svc=$(find outbound-httpclient/src/main/java/$p/feature -name '*Service.java' 2>/dev/null | head -1)
if [ -n "$svc" ]; then has "$svc" 'implements .*SPI' "$svc implements no SPI"; else fail "no Service under feature in outbound-httpclient"; fi
has app-server/pom.xml 'quarkus-smallrye-health' "the user's health dependency is gone"
has README.md '^## Operations$' "the user's Operations section is gone"
unchanged core/src/main/java/$p/feature/customer inbound-http-jsonapi/src/main/java/$p/feature/customer
no_commit
no_leftovers
ran app-server ArchitectureTest QuarkusConventionsTest CustomerReceiverTest ReservationLimitTest HealthTest
finish
