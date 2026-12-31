import Foundation
import XCTest

@testable import CampusAnswersEngine

final class HoursAnswerTests: XCTestCase {
	private func book() throws -> HoursBook {
		HoursBook(
			places: try decode(
				"""
				[
					{"name": "Stav Hall", "category": "Food", "schedule": [
						{"title": "Lunch", "hours": [{"days": ["Mo", "Tu", "We", "Th", "Fr"], "from": "10:30am", "to": "2:00pm"}]},
						{"title": "Dinner", "hours": [{"days": ["Mo", "Tu", "We", "Th", "Fr"], "from": "4:30pm", "to": "8:00pm"}]}
					]},
					{"name": "Library", "category": "Academics", "schedule": [
						{"title": "Hours", "hours": [{"days": ["Mo", "Tu", "We", "Th", "Fr"], "from": "8:00am", "to": "12:00am"}]}
					], "breakSchedule": {"winter": {"schedule": [
						{"title": "Hours", "isPhysicallyOpen": false, "hours": [], "notes": "Closed for Winter Break"}
					]}}},
					{"name": "Counseling", "category": "Wellness", "schedule": [
						{"title": "Hours", "hours": [], "notes": "By appointment"}
					]}
				]
				"""),
			calendar: try decode(#"{"breaks": {"winter": {"start": "2027-01-11", "end": "2027-01-13"}}}"#),
			timeZone: chicago)
	}

	private func answer(_ name: String, _ moment: String) throws -> String {
		let book = try book()
		let place = try XCTUnwrap(book.places.first { $0.name == name })
		return plainSpaces(writer.hours(of: place, in: book, at: at(moment)))
	}

	func testAnOpenPlaceSaysUntilWhenAndForWhat() throws {
		XCTAssertEqual(try answer("Stav Hall", "2027-01-04 12:15"), "Stav Hall is open until 2 PM (Lunch).")
	}

	func testAPlaceWithOneSetOfHoursLeavesItsTitleOut() throws {
		XCTAssertEqual(try answer("Library", "2027-01-04 12:15"), "Library is open until midnight.")
	}

	func testAPlaceShutBetweenMealsSaysWhenItOpens() throws {
		XCTAssertEqual(try answer("Stav Hall", "2027-01-04 15:00"), "Stav Hall is closed. It opens at 4:30 PM (Dinner).")
	}

	func testAPlaceDoneForTheDaySaysWhenItNextOpens() throws {
		XCTAssertEqual(
			try answer("Stav Hall", "2027-01-08 21:00"),
			"Stav Hall is closed for the rest of today. It next opens on Monday at 10:30 AM (Lunch).")
		XCTAssertEqual(
			try answer("Stav Hall", "2027-01-10 12:00"),
			"Stav Hall is closed today. It next opens tomorrow at 10:30 AM (Lunch).")
	}

	/// The next opening is read against the breaks still to come, not today's hours.
	func testABreakPutsTheNextOpeningPastItsEnd() throws {
		XCTAssertEqual(
			try answer("Library", "2027-01-11 12:00"),
			"Library is closed today. Closed for Winter Break. It next opens on Thursday at 8 AM.")
		XCTAssertEqual(
			try answer("Library", "2027-01-10 12:00"),
			"Library is closed today. It next opens on Thursday at 8 AM.")
	}

	func testAPlaceWithNoHoursIsNotCalledClosed() throws {
		XCTAssertEqual(try answer("Counseling", "2027-01-04 12:00"), "Counseling has no posted hours. By appointment.")
	}

	func testAnotherDaysHours() throws {
		let book = try book()
		func answer(_ name: String, _ day: String) throws -> String {
			let place = try XCTUnwrap(book.places.first { $0.name == name })
			return plainSpaces(writer.hours(of: place, in: book, onDayOf: at(day), now: at("2027-01-04 12:00")))
		}
		XCTAssertEqual(
			try answer("Stav Hall", "2027-01-05 00:00"),
			"Stav Hall’s hours tomorrow: 10:30 AM to 2 PM (Lunch) and 4:30 PM to 8 PM (Dinner).")
		XCTAssertEqual(try answer("Stav Hall", "2027-01-09 00:00"), "Stav Hall is closed on Saturday.")
		XCTAssertEqual(
			try answer("Library", "2027-01-12 00:00"),
			"Library is closed on Tuesday, January 12. Closed for Winter Break.")
	}

	func testAnAnswerFromAnOldCopySaysSo() {
		XCTAssertEqual(
			writer.answer("Library is closed today.", staleSince: at("2027-01-02 09:00")),
			"Library is closed today. I couldn’t reach the server, so this is from January 2.")
	}

	func testATwentyFourHourClockKeepsItsMinutes() {
		let german = AnswerWriter(timeZone: chicago, locale: Locale(identifier: "de_DE"))
		XCTAssertEqual(german.time(at("2027-01-04 20:00")), "20:00")
	}

	/// One unreadable row must not turn "open" into "closed": the whole place is left out.
	func testAPlaceWithAnUnreadableRowIsLeftOut() throws {
		let places: Lossy<Place> = try decode(
			"""
			[
				{"name": "Broken", "category": "Food", "schedule": [{"title": "Hours", "hours": [{"days": ["Mo"], "from": "noon", "to": "1:00pm"}]}]},
				{"name": "Fine", "category": "Food", "schedule": []}
			]
			""")
		XCTAssertEqual(places.elements.map(\.name), ["Fine"])
	}
}
