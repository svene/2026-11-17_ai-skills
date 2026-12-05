#!/usr/bin/env bash
# user-edits.sh <project-dir>: the changes a user makes to a fresh tta project (shop / org.acme.shop) before
# adding a Technique, as one commit. The acceptance scenario of the skills:
#   - a customer slice of their own: Customer + CustomerHandler in core, CustomerReceiver (/api/customers) with an
#     inline check, and its test;
#   - a business rule in ReservationReceiver.validate(): at most 20 persons (only while that method exists), and its test;
#   - quarkus-smallrye-health in app-server/pom.xml, and its test;
#   - an "## Operations" section in the README.
set -euo pipefail
p=$1
pkg=org/acme/shop
core=$p/core/src/main/java/$pkg/feature/customer
api=$p/inbound-http-jsonapi/src/main/java/$pkg/feature/customer
test=$p/app-server/src/test/java/$pkg
mkdir -p "$core" "$api" "$test/feature/customer" "$test/ops"

cat >"$core/Customer.java" <<'EOF'
package org.acme.shop.feature.customer;

public record Customer(String name, String email) {
}
EOF

cat >"$core/CustomerHandler.java" <<'EOF'
package org.acme.shop.feature.customer;

import jakarta.enterprise.context.ApplicationScoped;
import org.jboss.logging.Logger;

import java.util.List;
import java.util.concurrent.CopyOnWriteArrayList;

@ApplicationScoped
public class CustomerHandler {

    private static final Logger LOG = Logger.getLogger(CustomerHandler.class);

    private final List<Customer> customers = new CopyOnWriteArrayList<>();

    public int register(Customer customer) {
        LOG.infof("CUSTOMER_REGISTERING name=%s", customer.name());
        customers.add(customer);
        return customers.size();
    }

    public List<Customer> customers() {
        return List.copyOf(customers);
    }
}
EOF

cat >"$api/CustomerReceiver.java" <<'EOF'
package org.acme.shop.feature.customer;

import org.acme.shop.cross.jsonapi.BadRequest;
import org.acme.shop.cross.jsonapi.ViolationJson;
import jakarta.inject.Inject;
import jakarta.ws.rs.Consumes;
import jakarta.ws.rs.POST;
import jakarta.ws.rs.Path;
import jakarta.ws.rs.Produces;
import jakarta.ws.rs.core.MediaType;
import jakarta.ws.rs.core.Response;
import org.jboss.logging.Logger;

import java.util.ArrayList;
import java.util.List;

@Path("/api/customers")
public class CustomerReceiver {

    private static final Logger LOG = Logger.getLogger(CustomerReceiver.class);

    @Inject
    CustomerHandler customerHandler;

    public record CustomerJson(String name, String email) {
    }

    public record RegisteredJson(int id) {
    }

    @POST
    @Consumes(MediaType.APPLICATION_JSON)
    @Produces(MediaType.APPLICATION_JSON)
    public Response register(CustomerJson request) {
        LOG.infof("CUSTOMER_RECEIVED %s", request);
        List<ViolationJson> violations = new ArrayList<>();
        if (request == null || request.name() == null || request.name().isBlank()) {
            violations.add(new ViolationJson("name", "must not be blank"));
        }
        if (request != null && request.email() != null && !request.email().contains("@")) {
            violations.add(new ViolationJson("email", "must be an email address"));
        }
        if (!violations.isEmpty()) {
            return BadRequest.of(LOG, "CUSTOMER_INVALID", violations);
        }
        int id = customerHandler.register(new Customer(request.name(), request.email()));
        return Response.status(Response.Status.CREATED).entity(new RegisteredJson(id)).build();
    }
}
EOF

cat >"$test/feature/customer/CustomerReceiverTest.java" <<'EOF'
package org.acme.shop.feature.customer;

import io.quarkus.test.junit.QuarkusTest;
import org.junit.jupiter.api.Test;

import static io.restassured.RestAssured.given;
import static org.hamcrest.Matchers.contains;

@QuarkusTest
class CustomerReceiverTest {

    @Test
    void registers_aCustomer() {
        given().contentType("application/json").body("{\"name\": \"Ada\", \"email\": \"ada@example.org\"}")
            .when().post("/api/customers")
            .then().statusCode(201);
    }

    @Test
    void rejects_blankName() {
        given().contentType("application/json").body("{\"name\": \" \", \"email\": \"ada@example.org\"}")
            .when().post("/api/customers")
            .then().statusCode(400)
            .body("field", contains("name"));
    }

    @Test
    void rejects_emailWithoutAt() {
        given().contentType("application/json").body("{\"name\": \"Ada\", \"email\": \"ada\"}")
            .when().post("/api/customers")
            .then().statusCode(400)
            .body("field", contains("email"));
    }
}
EOF

receiver=$p/inbound-http-jsonapi/src/main/java/$pkg/feature/reservation/ReservationReceiver.java
if grep -q 'static List<ViolationJson> validate(' "$receiver"; then
  python3 - "$receiver" <<'EOF'
import sys
p = sys.argv[1]; s = open(p).read()
old = 'violations.add(new ViolationJson("persons", "must be greater than 0"));\n        }'
assert old in s, "ReservationReceiver.validate() has changed shape"
s = s.replace(old, old[:-1] + '} else if (Integer.parseInt(persons) > 20) {\n'
              '            violations.add(new ViolationJson("persons", "must be at most 20"));\n        }')
open(p, 'w').write(s)
EOF
  mkdir -p "$test/feature/reservation"
  cat >"$test/feature/reservation/ReservationLimitTest.java" <<'EOF'
package org.acme.shop.feature.reservation;

import io.quarkus.test.junit.QuarkusTest;
import org.junit.jupiter.api.Test;

import static io.restassured.RestAssured.given;
import static org.hamcrest.Matchers.contains;

/** Our house rule: a table takes at most 20 persons. */
@QuarkusTest
class ReservationLimitTest {

    @Test
    void accepts_20() {
        given().contentType("application/json").body("{\"name\": \"big-party\", \"persons\": 20}")
            .when().post("/api/reservations")
            .then().statusCode(201);
    }

    @Test
    void rejects_21() {
        given().contentType("application/json").body("{\"name\": \"too-big-party\", \"persons\": 21}")
            .when().post("/api/reservations")
            .then().statusCode(400)
            .body("field", contains("persons"));
    }
}
EOF
fi

python3 - "$p/app-server/pom.xml" <<'EOF'
import sys
p = sys.argv[1]; s = open(p).read()
dep = ('    <dependency>\n      <groupId>io.quarkus</groupId>\n      <artifactId>quarkus-smallrye-health</artifactId>\n'
       '    </dependency>\n')
i = s.rindex('  </dependencies>')
open(p, 'w').write(s[:i] + dep + s[i:])
EOF

cat >"$test/ops/HealthTest.java" <<'EOF'
package org.acme.shop.ops;

import io.quarkus.test.junit.QuarkusTest;
import org.junit.jupiter.api.Test;

import static io.restassured.RestAssured.given;

@QuarkusTest
class HealthTest {

    @Test
    void isReady() {
        given().when().get("/q/health/ready").then().statusCode(200);
    }
}
EOF

cat >>"$p/README.md" <<'EOF'

## Operations

Health checks: `/q/health/live` and `/q/health/ready` (SmallRye Health). Our house rule: a reservation takes at most 20 persons.
EOF

cd "$p" && git add -A && git commit -q -m "Customer slice, max 20 persons, health check, operations notes"
