import XCTest

@testable import CampusAnswersEngine

final class CampusNamesTests: XCTestCase {
	private let names = [
		"Stav Hall", "The Cage", "Skoglund", "Skoglund Pool", "Rølvaag Library", "Halvorson Music Library",
		"Lion's Pantry", "Cub/Target", "St. Olaf College",
	]

	private func matches(_ query: String) -> [String] {
		CampusNames.matches(query, in: names) { [$0] + CampusNames.synonyms(for: $0) }
	}

	func testWhatPeopleSayFindsThePlace() {
		XCTAssertEqual(matches("stav"), ["Stav Hall"])
		XCTAssertEqual(matches("Stav dining hall"), ["Stav Hall"])
		XCTAssertEqual(matches("cage"), ["The Cage"])
		XCTAssertEqual(matches("rolvaag"), ["Rølvaag Library"])
		XCTAssertEqual(matches("lions pantry"), ["Lion's Pantry"])
		XCTAssertEqual(matches("Target"), ["Cub/Target"])
		XCTAssertEqual(matches("st olaf"), ["St. Olaf College"])
	}

	func testAnExactNameBeatsALongerOne() {
		XCTAssertEqual(matches("skoglund"), ["Skoglund"])
	}

	/// More than one match lets Siri ask which.
	func testAnUnclearNameKeepsEveryMatch() {
		XCTAssertEqual(matches("library"), ["Rølvaag Library", "Halvorson Music Library"])
	}

	func testNothingAlikeMatchesNothing() {
		XCTAssertEqual(matches("swimming"), [])
		XCTAssertEqual(matches("the"), [])
	}
}
