#!/usr/bin/env bash
# OpenAPI is in (both specs, the Contracts, the Contract test), the user's customer endpoint and max-20 rule are in the
# spec, no exception hides them, the user's edits are kept, nothing is committed.
set -euo pipefail
. "$TESTS_DIR/common/checks.sh"

p=org/acme/shop api=inbound-http-jsonapi vm=inbound-http-json-vm
spec=$api/src/main/openapi/$api.yaml
customer=$api/src/main/java/$p/feature/customer/CustomerReceiver.java
tests=app-server/src/test/java/$p
choice openapi true
[ -f $vm/src/main/openapi/$vm.yaml ] || fail "the view models have no spec"
has $spec '^  /api/customers:' "the customer endpoint is not in the spec"
has $spec 'maximum: 20' "the max-20 rule is not in the spec"
has $api/pom.xml '<apiPackage>org\.acme\.shop\.feature\.customer</apiPackage>' "no generator execution for the customer slice"
has $customer 'implements CustomerContract' "CustomerReceiver implements no Contract"
lacks $customer '@(Path|POST|Consumes|Produces)\b' "CustomerReceiver still has JAX-RS annotations of its own"
has $api/src/test/java/$p/cross/contract/WireTypeStructureTest.java 'NOT_WIRE_TYPES = Set\.of\(\);' "NOT_WIRE_TYPES hides a record"
# the wire did not change: the user's tests still assert what they did
has $tests/feature/customer/CustomerReceiverTest.java 'statusCode\(201\)' "the 201 assertion is gone"
has $tests/feature/customer/CustomerReceiverTest.java 'contains\("#/name"\)' "the assertion on #/name is gone"
has $tests/feature/customer/CustomerReceiverTest.java 'contains\("#/email"\)' "the assertion on #/email is gone"
has $tests/feature/reservation/ReservationLimitTest.java 'contains\("#/persons"\)' "the assertion on #/persons is gone"
grep -B3 -E '^(public )?class ' $tests/feature/customer/CustomerReceiverTest.java $tests/feature/reservation/ReservationLimitTest.java \
  | grep -q '@InvalidInput' && fail "@InvalidInput on a whole test class of the user"
has $api/src/main/java/$p/feature/reservation/ReservationReceiver.java 'must be at most 20' "the user's rule is gone"
has app-server/pom.xml 'quarkus-smallrye-health' "the user's health dependency is gone"
has README.md '^## Operations$' "the user's Operations section is gone"
[ -x bin/openapi-breaking ] || fail "no executable bin/openapi-breaking"
unchanged core
no_commit
no_leftovers
ran $api WireTypeStructureTest
ran $vm WireTypeStructureTest
ran app-server ContractCoverageTest RequiredFieldsTest SpecServedTest HtmxHonoConventionsTest ReservationUiTest ReservationLimitTest CustomerReceiverTest HealthTest ArchitectureTest
finish
