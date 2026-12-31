import Foundation
import XCTest

@testable import CampusAnswersEngine

final class IndexStampTests: XCTestCase {
	private let stamp = IndexStamp(digest: "abc", indexedAt: at("2027-01-04 09:00"))

	func testAnIndexOfTheSameFactsStandsForTwoWeeks() {
		XCTAssertTrue(stamp.covers("abc", at: at("2027-01-04 09:00")))
		XCTAssertTrue(stamp.covers("abc", at: at("2027-01-18 08:59")))
		// Spotlight drops an item a month after it was indexed, so the same facts are indexed again.
		XCTAssertFalse(stamp.covers("abc", at: at("2027-01-18 09:00")))
	}

	func testChangedFactsAreIndexedAtOnce() {
		XCTAssertFalse(stamp.covers("abd", at: at("2027-01-04 09:01")))
	}

	/// A clock set back says nothing about how old the index is.
	func testAnIndexFromTheFutureDoesNotStand() {
		XCTAssertFalse(stamp.covers("abc", at: at("2027-01-03 09:00")))
	}
}
