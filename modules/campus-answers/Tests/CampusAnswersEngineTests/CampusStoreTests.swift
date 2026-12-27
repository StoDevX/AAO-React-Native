import Foundation
import XCTest

@testable import CampusAnswersEngine

final class CampusStoreTests: XCTestCase {
	/// A server the tests can change, and the clock.
	private final class World: @unchecked Sendable {
		var answers: [String: Result<String, CampusStoreError>] = [:]
		var asked: [String] = []
		var now = at("2027-01-04 12:00")
	}

	private let world = World()
	private var directory = URL(fileURLWithPath: "/")
	private let configuration = CampusConfiguration(
		campus: "edu.stolaf", timeZone: "America/Chicago",
		hours: URL(string: "https://campus.example/hours"), breaks: URL(string: "https://campus.example/breaks"),
		dictionary: URL(string: "https://campus.example/dictionary"))

	override func setUp() {
		directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
		world.answers = [
			"/hours": .success(#"{"data": [{"name": "Stav Hall", "category": "Food", "schedule": []}]}"#),
			"/breaks": .success(#"{"data": {"timezone": "America/Chicago", "breaks": {}}}"#),
			"/dictionary": .success(#"{"data": [{"word": "SGA", "definition": "Student government."}]}"#),
		]
	}

	override func tearDown() {
		try? FileManager.default.removeItem(at: directory)
	}

	/// A store over the same directory, as each launch of the app makes.
	private func store() -> CampusStore {
		let world = world
		return CampusStore(
			directory: directory,
			fetch: { url in
				world.asked.append(url.path)
				return Data(try (world.answers[url.path] ?? .failure(.status(404))).get().utf8)
			},
			now: { world.now })
	}

	private func assertThrows<Value>(
		_ expected: CampusStoreError, _ body: () async throws -> Value, line: UInt = #line
	) async {
		do {
			_ = try await body()
			XCTFail("Expected \(expected)", line: line)
		} catch {
			XCTAssertEqual(error as? CampusStoreError, expected, line: line)
		}
	}

	func testALaterLaunchStillKnowsTheCampus() async throws {
		try await store().configure(configuration)
		let places = try await store().hours().value.places.map(\.name)
		XCTAssertEqual(places, ["Stav Hall"])
	}

	func testWithNoCampusThereIsNothingToAnswer() async throws {
		await assertThrows(.noCampus) { try await store().hours() }
		try await store().configure(configuration)
		try await store().configure(nil)
		await assertThrows(.noCampus) { try await store().hours() }
	}

	func testAFeatureTheCampusLacksIsNotOffered() async throws {
		try await store().configure(configuration)
		await assertThrows(.notOffered) { try await store().buses() }
	}

	func testAFreshCopyIsNotFetchedAgain() async throws {
		try await store().configure(configuration)
		_ = try await store().dictionary()
		_ = try await store().dictionary()
		XCTAssertEqual(world.asked, ["/dictionary"])
	}

	func testAnOldCopyStandsInWhenTheServerIsDownAndSaysSo() async throws {
		try await store().configure(configuration)
		_ = try await store().dictionary()
		let fetchedAt = world.now
		world.now = at("2027-01-08 12:00")
		world.answers["/dictionary"] = .failure(.status(503))

		let loaded = try await store().dictionary()
		XCTAssertEqual(loaded.value.map(\.word), ["SGA"])
		XCTAssertEqual(loaded.staleSince, fetchedAt)
	}

	func testAnUnreadableAnswerNeverReplacesASavedOne() async throws {
		try await store().configure(configuration)
		_ = try await store().dictionary()
		world.now = at("2027-01-08 12:00")
		world.answers["/dictionary"] = .success("<html>")
		_ = try await store().dictionary()
		let words = try await store().dictionary().value.map(\.word)
		XCTAssertEqual(words, ["SGA"])
	}

	func testAnotherCampusNeverReadsThisOnesCopy() async throws {
		try await store().configure(configuration)
		_ = try await store().dictionary()
		var other = configuration
		other.campus = "edu.carleton"
		other.dictionary = URL(string: "https://other.example/words")
		try await store().configure(other)
		await assertThrows(.status(404)) { try await store().dictionary() }
	}

	func testACampusWithNoBreakCalendarKeepsItsUsualHours() async throws {
		world.answers["/breaks"] = .failure(.status(404))
		try await store().configure(configuration)
		let places = try await store().hours().value.places
		XCTAssertEqual(places.count, 1)
	}

	/// Without the calendar, a place shut for a break would be called open.
	func testABreakCalendarThatFailsIsAFailure() async throws {
		world.answers["/breaks"] = .failure(.status(503))
		try await store().configure(configuration)
		await assertThrows(.status(503)) { try await store().hours() }
	}
}
