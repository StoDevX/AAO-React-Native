import Foundation
import XCTest

@testable import CampusAnswersEngine

final class BusAnswerTests: XCTestCase {
	private func book() throws -> BusBook {
		BusBook(
			lines: try decode(
				"""
				[
					{"line": "Express Bus", "timezone": "America/Chicago", "schedules": [{
						"days": ["Mo", "Tu", "We", "Th", "Fr", "Sa"],
						"stops": ["St. Olaf College", "Library", "Carleton College", "Cub/Target", "Carleton College", "St. Olaf College"],
						"times": [
							["3:00pm", "3:08pm", "3:12pm", "3:26pm", "3:41pm", "3:50pm"],
							["4:00pm", false, "4:12pm", "4:26pm", "4:41pm", "4:50pm"],
							["5:00pm", "5:08pm", "5:12pm", "5:26pm", "5:41pm", "5:50pm"]
						],
						"closures": [{"date": "2027-01-01", "name": "New Years Day"}]
					}]},
					{"line": "Red Line", "schedules": [{
						"days": ["Mo", "Tu", "We", "Th", "Fr"],
						"stops": ["Northfield Depot", "Cub/Target"],
						"times": [["2:00pm", "2:26pm"], ["6:00pm", "6:26pm"]]
					}]},
					{"line": "Oles Go", "hidden": true, "schedules": [{"days": ["Mo"], "stops": ["Schedule"], "times": [["9:30am"]]}]}
				]
				"""),
			timeZone: chicago)
	}

	private func answer(to destination: String, from origin: String? = "St. Olaf College", _ moment: String) throws -> String {
		plainSpaces(writer.nextBus(to: destination, from: origin, in: try book(), at: at(moment)))
	}

	func testTheNextBusSaysWhenToBoardAndWhenItArrives() throws {
		XCTAssertEqual(
			try answer(to: "Cub/Target", "2027-01-04 14:10"),
			"The next bus to Cub/Target is the Express Bus. It leaves St. Olaf College at 3 PM and arrives at 3:26 PM. "
				+ "After that: 4 PM (Express Bus) and 5 PM (Express Bus).")
	}

	func testABusLeavingThisMinuteStillCounts() throws {
		XCTAssertTrue(try answer(to: "Cub/Target", "2027-01-04 15:00").contains("at 3 PM"))
		XCTAssertTrue(try answer(to: "Cub/Target", "2027-01-04 15:01").contains("at 4 PM"))
	}

	func testTheLastBusSaysSo() throws {
		XCTAssertEqual(
			try answer(to: "Cub/Target", "2027-01-04 16:30"),
			"The next bus to Cub/Target is the Express Bus. It leaves St. Olaf College at 5 PM and arrives at 5:26 PM. "
				+ "It’s the last one today.")
	}

	func testAStopTheRoundSkipsHasNoTrip() throws {
		XCTAssertTrue(try answer(to: "Library", "2027-01-04 15:30").contains("at 5 PM"))
	}

	/// A line calling twice at a stop gets there at the first call, not the way back.
	func testARideEndsAtTheFirstCall() throws {
		XCTAssertTrue(try answer(to: "Carleton College", "2027-01-04 14:10").contains("arrives at 3:12 PM"))
	}

	/// A loop calls at Carleton on the way out and again on the way back. The
	/// ride to St. Olaf boards on the way back, not 29 minutes earlier.
	func testALoopBoardsAtTheLastCallBeforeTheDestination() throws {
		XCTAssertEqual(
			try answer(to: "St. Olaf College", from: "Carleton College", "2027-01-04 14:10"),
			"The next bus to St. Olaf College is the Express Bus. It leaves Carleton College at 3:41 PM and arrives at 3:50 PM. "
				+ "After that: 4:41 PM (Express Bus) and 5:41 PM (Express Bus).")
	}

	func testADayWithNoServiceLooksAhead() throws {
		// New Year's Day is a closure, though a Friday; the Express runs that Saturday.
		XCTAssertEqual(
			try answer(to: "Cub/Target", "2027-01-01 12:00"),
			"There are no more buses to Cub/Target from St. Olaf College today. The next bus to Cub/Target is the Express Bus. "
				+ "It leaves St. Olaf College tomorrow at 3 PM and arrives at 3:26 PM.")
	}

	func testStopsWithNoRideBetweenThemFallBackToArrivals() throws {
		XCTAssertEqual(
			try answer(to: "Cub/Target", from: "Library Annex", "2027-01-04 17:30"),
			"There’s no direct trip listed from Library Annex to Cub/Target. "
				+ "The next bus to stop at Cub/Target is the Red Line, at 6:26 PM. It’s the last one today.")
	}

	func testAskingForTheHomeStopGivesArrivalsThere() throws {
		XCTAssertTrue(
			try answer(to: "St. Olaf College", "2027-01-04 15:30")
				.hasPrefix("The next bus to stop at St. Olaf College is the Express Bus, at 3:50 PM."))
	}

	func testARetiredLineIsLeftOut() throws {
		XCTAssertFalse(try book().stops.map(\.name).contains("Schedule"))
		XCTAssertEqual(try book().stops.first { $0.name == "Cub/Target" }?.lines, ["Express Bus", "Red Line"])
	}
}
