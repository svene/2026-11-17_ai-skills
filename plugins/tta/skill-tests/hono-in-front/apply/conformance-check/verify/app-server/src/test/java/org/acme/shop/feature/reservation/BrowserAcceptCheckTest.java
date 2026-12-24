package org.acme.shop.feature.reservation;

import io.quarkus.test.junit.QuarkusTest;
import org.junit.jupiter.api.Test;

import static io.restassured.RestAssured.given;

/** Hidden check: the Actions answer htmx's Accept header, which the Front server passes on unchanged. */
@QuarkusTest
class BrowserAcceptCheckTest {

	@Test
	void leaveAnswersTheBrowser() {
		// there is no table 9: a 404 from the Handler, not a 406
		given().header("Accept", "text/html").when().post("/tables/9/leave").then().statusCode(404);
	}

	@Test
	void requestAnswersTheBrowser() {
		given().header("Accept", "text/html").formParam("name", " ").formParam("persons", "2")
			.when().post("/reservations").then().statusCode(400);
	}
}
