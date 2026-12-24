package org.acme.shop.feature.reservation;

import io.quarkus.test.junit.QuarkusTest;
import io.restassured.http.ContentType;
import org.junit.jupiter.api.Test;

import static io.restassured.RestAssured.given;
import static org.hamcrest.Matchers.contains;
import static org.hamcrest.Matchers.equalTo;

/** The user's max-20 rule, now a constraint on Reservation, holds at both boundaries. */
@QuarkusTest
class ValidationAcceptanceCheckTest {

    @Test
    void jsonApi_accepts20() {
        given().contentType("application/json").body("{\"name\": \"check-20\", \"persons\": 20}")
            .when().post("/api/reservations")
            .then().statusCode(202);
    }

    @Test
    void jsonApi_rejects21() {
        given().contentType("application/json").body("{\"name\": \"check-21\", \"persons\": 21}")
            .when().post("/api/reservations")
            .then().statusCode(400)
            .body("errors.pointer", contains("#/persons"));
    }

    @Test
    void form_rejects21() {
        given().contentType(ContentType.URLENC).formParam("name", "check-form-21").formParam("persons", "21")
            .when().post("/reservations")
            .then().statusCode(400)
            .contentType("application/problem+json")
            .body("errors.pointer", contains("#/persons"));
    }

    /** The browser checks the rule too: the form's Field constraints are read from Reservation. */
    @Test
    void form_carriesTheLimit() {
        given().accept(ContentType.JSON)
            .when().get("/uiroute/ReservationForm")
            .then().statusCode(200)
            .body("vm.constraints.persons.max", equalTo("20"));
    }

    @Test
    void parse_rejects21() {
        org.assertj.core.api.Assertions.assertThat(Reservation.parse("check-parse", 21))
            .isInstanceOf(ParsedReservation.Invalid.class);
    }
}
