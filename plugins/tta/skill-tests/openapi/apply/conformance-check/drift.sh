#!/usr/bin/env python3
"""drift.sh <project-dir>: plants the deviations the conformance check has to find (see setup) in a fresh project.
Edits the generated files in place, so the rest of them stays what the pinned tta generates."""
import sys
from pathlib import Path

root = Path(sys.argv[1])
api = root / "inbound-http-jsonapi"
java = "src/main/java/org/acme/shop"
test = "src/test/java/org/acme/shop"


def edit(path, *changes):
    text = path.read_text()
    for old, new in changes:
        assert text.count(old) == 1, f"{path.name} has changed shape: {old!r} occurs {text.count(old)} times"
        text = text.replace(old, new)
    path.write_text(text)


def write(path, text):
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text)


write(api / java / "feature/hours/OpeningHoursJson.java", """package org.acme.shop.feature.hours;

import io.quarkus.runtime.annotations.RegisterForReflection;

@RegisterForReflection
public record OpeningHoursJson(String opens, String closes) {
}
""")
write(api / java / "feature/hours/OpeningHoursReceiver.java", """package org.acme.shop.feature.hours;

import io.smallrye.common.annotation.RunOnVirtualThread;
import jakarta.ws.rs.GET;
import jakarta.ws.rs.Path;
import jakarta.ws.rs.Produces;
import jakarta.ws.rs.core.MediaType;
import jakarta.ws.rs.core.Response;

/** When the restaurant is open. */
@RunOnVirtualThread
@Path("/api/opening-hours")
public class OpeningHoursReceiver {

    @GET
    @Produces(MediaType.APPLICATION_JSON)
    public Response openingHours() {
        return Response.ok(new OpeningHoursJson("11:30", "23:00")).build();
    }
}
""")
write(root / "app-server" / test / "feature/hours/OpeningHoursReceiverTest.java", """package org.acme.shop.feature.hours;

import org.acme.shop.cross.contract.InvalidInput;
import io.quarkus.test.junit.QuarkusTest;
import org.junit.jupiter.api.Test;

import static io.restassured.RestAssured.given;
import static org.hamcrest.Matchers.is;

@QuarkusTest
class OpeningHoursReceiverTest {

    @Test
    @InvalidInput
    void answers_theOpeningHours() {
        given().when().get("/api/opening-hours")
            .then().statusCode(200)
            .body("opens", is("11:30"));
    }
}
""")
edit(api / test / "cross/contract/WireTypeStructureTest.java",
     ("NOT_WIRE_TYPES = Set.of();", 'NOT_WIRE_TYPES = Set.of("OpeningHoursJson");'))
edit(api / java / "feature/order/OrderReceiver.java", (
    'violations.add(new FieldViolation(List.of("quantity"), "must be greater than 0"));\n        }',
    """violations.add(new FieldViolation(List.of("quantity"), "must be greater than 0"));
        } else if (Integer.parseInt(quantity) > 50) {
            violations.add(new FieldViolation(List.of("quantity"), "must be at most 50"));
        }"""))
(root / ".github/workflows/openapi.yml").unlink()
