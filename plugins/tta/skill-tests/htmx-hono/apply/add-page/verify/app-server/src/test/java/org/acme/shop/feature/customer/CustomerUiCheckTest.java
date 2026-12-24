package org.acme.shop.feature.customer;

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

/** Hidden check of the customer page the agent built: its Page URL, the envelope, the 204 + HX-Trigger, the 400 problem details. */
@QuarkusTest
class CustomerUiCheckTest {

	@Test
	void pageUrlAnswersTheShell() {
		given().accept("text/html")
			.when().get("/customers")
			.then().statusCode(200).contentType("text/html").body(containsString("<main id=\"app\""));
	}

	@Test
	void pageIsAnEnvelope() {
		given().accept(ContentType.JSON)
			.when().get("/uiroute/CustomerPage")
			.then().statusCode(200).body("route", is("CustomerPage")).body("vm", notNullValue());
	}

	@Test
	void registeringIs204WithAnEventAndShowsUpOnThePage() {
		given().contentType(ContentType.URLENC).formParam("name", "Ada Check").formParam("email", "ada@check.example")
			.when().post("/customers")
			.then().statusCode(204).header("HX-Trigger", not(emptyOrNullString()));
		given().accept(ContentType.JSON)
			.when().get("/uiroute/CustomerPage")
			.then().statusCode(200).body(containsString("Ada Check"));
	}

	@Test
	void blankNameIs400ProblemDetailsWithAPointer() {
		given().contentType(ContentType.URLENC).formParam("name", " ").formParam("email", "x@check.example")
			.when().post("/customers")
			.then().statusCode(400).contentType("application/problem+json").body("errors.pointer", contains("#/name"));
	}
}
