#!/usr/bin/env bash
. "$TESTS_DIR/common/checks.sh"
main=src/main/java/org/acme/shop/feature
no_commit
no_leftovers
choice validation true
has core/$main/reservation/Reservation.java '@Max\((value *= *)?20' "the max-20 rule is not a @Max(20) on Reservation"
has core/$main/reservation/Reservation.java '@DomainValue' "Reservation is not a @DomainValue"
for pom in core app-server; do
  has $pom/pom.xml 'tta-validation-processor' "$pom/pom.xml does not name the annotation processor"
done
lacks inbound-http-jsonapi/$main/reservation/ReservationReceiver.java 'validate\(' "ReservationReceiver still has validate()"
lacks inbound-http-json-vm/$main/reservation/ReservationActionReceiver.java 'validate\(' "ReservationActionReceiver still has validate()"
has app-server/pom.xml 'quarkus-smallrye-health' "the health dependency is gone"
has README.md '^## Operations' "the README lost the user's section"
has README.md '2026-12-06_tta/blob/main/docs/techniques/validation/README\.md' "the README's Architecture section lacks the link to tta's docs/techniques/validation/README.md"
unchanged core/$main/customer inbound-http-jsonapi/$main/customer app-server/src/test/java/org/acme/shop/feature/customer
ran app-server ValidationArchitectureTest ReservationLimitTest CustomerReceiverTest HealthTest ValidationAcceptanceCheckTest
ran core ReservationTest
finish
