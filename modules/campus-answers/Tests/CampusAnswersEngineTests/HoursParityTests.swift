import Foundation
import XCTest

@testable import CampusAnswersEngine

/// Asks Swift the questions source/features/campus-answers/__tests__/hours-parity.test.ts
/// asks the app's TypeScript, and expects the same answers.
final class HoursParityTests: XCTestCase {
	private struct Fixture: Decodable {
		struct Case: Decodable {
			let place: String
			let at: String
			let status: String
		}
		let places: [Place]
		let breaks: [String: BreakCalendar.Interval]
		let cases: [Case]
	}

	func testEveryStatusMatchesTheApps() throws {
		let file = URL(fileURLWithPath: #filePath)
			.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
			.appendingPathComponent("__fixtures__/hours-parity.json")
		let fixture = try JSONDecoder().decode(Fixture.self, from: Data(contentsOf: file))
		let book = HoursBook(
			places: fixture.places, calendar: BreakCalendar(breaks: fixture.breaks), timeZone: chicago)

		XCTAssertFalse(fixture.cases.isEmpty)
		for question in fixture.cases {
			let place = try XCTUnwrap(book.places.first { $0.name == question.place })
			let moment = at(question.at)
			XCTAssertEqual(
				book.status(of: place, at: moment).appWords(at: moment), question.status,
				"\(question.place) at \(question.at)")
		}
	}
}
