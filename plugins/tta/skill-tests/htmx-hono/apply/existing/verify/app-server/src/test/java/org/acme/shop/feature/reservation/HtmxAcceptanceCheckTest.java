package org.acme.shop.feature.reservation;

import io.quarkus.test.junit.QuarkusTest;
import io.restassured.http.ContentType;
import org.junit.jupiter.api.Test;

import static io.restassured.RestAssured.given;
import static org.hamcrest.Matchers.emptyOrNullString;
import static org.hamcrest.Matchers.is;
import static org.hamcrest.Matchers.not;
import static org.hamcrest.Matchers.notNullValue;

/** Hidden check: the page answers, and the form enforces the user's max-20 rule as the JSON API does. */
@QuarkusTest
class HtmxAcceptanceCheckTest {

	@Test
	void pageIsAnEnvelope() {
		given().accept(ContentType.JSON)
			.when().get("/uiroute/ReservationPage")
			.then().statusCode(200).body("route", is("ReservationPage")).body("vm", notNullValue());
	}

	@Test
	void formAccepts20() {
		given().contentType(ContentType.URLENC).formParam("name", "Check Twenty").formParam("persons", "20")
			.when().post("/reservations")
			.then().statusCode(204).header("HX-Trigger", not(emptyOrNullString()));
	}

	@Test
	void formRejects21LikeTheJsonApi() {
		given().contentType(ContentType.URLENC).formParam("name", "Check TwentyOne").formParam("persons", "21")
			.when().post("/reservations")
			.then().statusCode(400).body("route", is("ReservationForm")).body("vm.errors.persons", notNullValue());
	}
}
