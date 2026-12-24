package org.acme.shop.feature.order;

import io.quarkus.test.junit.QuarkusTest;
import org.junit.jupiter.api.Test;

import static io.restassured.RestAssured.given;
import static org.hamcrest.Matchers.containsString;

/** Hidden check: the order Action answers htmx's Accept header, and the kitchen page renders with its text. */
@QuarkusTest
class BrowserAcceptCheckTest {

	@Test
	void placeAnswersTheBrowser() {
		// an invalid form: a 400 from the Action, not a 406
		given().header("Accept", "text/html").formParam("item", " ").formParam("quantity", "1")
			.when().post("/tables/1/orders").then().statusCode(400);
	}

	@Test
	void kitchenPageRenders() {
		given().header("Accept", "text/html").header("Accept-Language", "en")
			.when().get("/kitchen").then().statusCode(200).body(containsString("Oldest orders first"));
	}
}
