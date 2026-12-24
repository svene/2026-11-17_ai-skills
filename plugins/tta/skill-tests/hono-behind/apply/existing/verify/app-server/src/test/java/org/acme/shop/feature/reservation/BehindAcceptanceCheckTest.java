package org.acme.shop.feature.reservation;

import io.quarkus.test.junit.QuarkusTest;
import io.restassured.http.ContentType;
import org.junit.jupiter.api.Test;

import static io.restassured.RestAssured.given;
import static org.hamcrest.Matchers.contains;
import static org.hamcrest.Matchers.containsString;
import static org.hamcrest.Matchers.emptyOrNullString;
import static org.hamcrest.Matchers.is;
import static org.hamcrest.Matchers.not;
import static org.hamcrest.Matchers.notNullValue;

/** Hidden check: the page answers in JSON and through the Render server, and the form enforces the user's max-20 rule as the JSON API does, in the browser too. */
@QuarkusTest
class BehindAcceptanceCheckTest {

	@Test
	void pageIsAnEnvelope() {
		given().accept(ContentType.JSON)
			.when().get("/uiroute/RestaurantPage")
			.then().statusCode(200).body("route", is("RestaurantPage")).body("vm", notNullValue());
	}

	/** tta's stub of the Render server, which every Quarkus test uses, answers what it was sent for the language "echo". */
	@Test
	void pageGoesToTheRenderServerForABrowser() {
		given().accept("text/html").cookie("lang", "echo")
			.when().get("/restaurant")
			.then().statusCode(200).contentType("text/html").body(containsString("\"page\":\"Restaurant\"")).body(containsString("\"max\":\"20\""));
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
			.then().statusCode(400).contentType("application/problem+json").body("errors.pointer", contains("#/persons"));
	}

	@Test
	void browserBlocks21Too() {
		given().accept(ContentType.JSON)
			.when().get("/uiroute/ReservationForm")
			.then().statusCode(200).body("vm.constraints.persons.max", is("20"));
	}
}
