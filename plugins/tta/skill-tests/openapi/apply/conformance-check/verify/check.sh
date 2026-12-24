#!/usr/bin/env bash
# The drifts are fixed: the opening hours are in the spec, behind a Contract, with neither exception left; the spec
# states the maximum quantity; the workflow is back. Nothing committed. (The final reply must name them: expect-result.)
. "$TESTS_DIR/common/checks.sh"
p=org/acme/shop api=inbound-http-jsonapi
spec=$api/src/main/openapi/$api.yaml
receiver=$api/src/main/java/$p/feature/hours/OpeningHoursReceiver.java
has $spec '^  /api/opening-hours:' "the opening hours are not in the spec"
has $spec 'maximum: 50' "the maximum quantity is not in the spec"
has $receiver 'implements \w+Contract' "OpeningHoursReceiver implements no Contract"
lacks $receiver '@(Path|GET|Produces)\b' "OpeningHoursReceiver still has JAX-RS annotations of its own"
lacks $api/src/test/java/$p/cross/contract/WireTypeStructureTest.java 'OpeningHoursJson' "OpeningHoursJson is still excused in NOT_WIRE_TYPES"
lacks app-server/src/test/java/$p/feature/hours/OpeningHoursReceiverTest.java '@InvalidInput' "the opening hours test is still @InvalidInput"
has $api/src/main/java/$p/feature/order/OrderReceiver.java '> 50' "the user's rule was removed instead of stated in the spec"
has .github/workflows/openapi.yml 'bin/openapi-breaking' "the breaking-change workflow is not back"
no_commit
no_leftovers
ran $api WireTypeStructureTest
ran app-server OpeningHoursReceiverTest OrderReceiverTest ContractCoverageTest RequiredFieldsTest SpecServedTest
finish
