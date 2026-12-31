import AppIntentsTesting
import XCTest

/// Siri's questions and Spotlight's results, asked the way iOS asks them:
/// through App Intents, of an app that is not running. iOS starts the app
/// itself then, with no launch arguments, so nothing here can lean on
/// `--uitesting`. Each test first launches the app with
/// `--sync-campus-answers`, which leaves Wiki Monkeys' data where the Swift in
/// modules/campus-answers reads it, and then closes it.
///
/// Tags: campus:example.college
@available(iOS 27.0, *)
final class CampusAnswersIntentTests: UITestCaseUnbooted {
	private let ids = TestIdentifiers.CampusAnswers.self
	private var definitions: IntentDefinitions!

	override func setUpWithError() throws {
		try super.setUpWithError()
		definitions = IntentDefinitions(bundleIdentifier: try Self.appBundleIdentifier())
		app.launchArguments.append(TestIdentifiers.LaunchArguments.syncCampusAnswers)
		app.launch()
	}

	override func tearDownWithError() throws {
		try super.tearDownWithError()
		// iOS may have started the app with no reset channel, which the next
		// test would wait on.
		app.terminate()
	}

	/// Siri resolves the word from what was said, then runs the intent, in an
	/// app iOS starts in the background.
	func testDefinesAWordWithTheAppClosed() throws {
		let ids = self.ids
		let definitions = self.definitions!
		let words = definitions.entities[ids.wordEntity]
		eventually("Siri should know \(ids.aWord) once the app has launched") {
			try await !words.entities(matching: ids.aWord).isEmpty
		}
		app.terminate()

		let answer = try finish("Defining \(ids.aWord)") { () -> String in
			let matches = try await words.entities(matching: ids.aWord)
			guard let word = matches.first else { throw NothingMatched(name: ids.aWord) }
			let result = try await definitions.intents[ids.defineWord].makeIntent(word: word).run()
			let text: String = try result.value
			return text
		}
		XCTAssertEqual(answer, ids.aWordsAnswer)
		XCTAssertNotEqual(
			app.state, .runningForeground,
			"A question should be answered without the app coming to the front")
	}

	/// Tapping a place in Spotlight runs its Open intent with only the place's
	/// identifier, in an app that is not running.
	func testOpeningAPlaceWithTheAppClosedShowsItsHours() throws {
		let ids = self.ids
		let definitions = self.definitions!
		let places = definitions.entities[ids.placeEntity]
		eventually("Siri should know \(ids.aPlace) once the app has launched") {
			try await !places.entities(matching: ids.aPlace).isEmpty
		}
		app.terminate()

		try finish("Opening \(ids.aPlace)") {
			let place = places.makeReference(identifier: ids.aPlace)
			try await definitions.intents[ids.openPlace].makeIntent(target: place).run()
		}
		HoursScreen(app: app).verifyDetailSheetTitled(ids.aPlace)
	}

	func testSpotlightFindsAPlace() throws {
		let ids = self.ids
		let places = definitions.entities[ids.placeEntity]
		eventually("Spotlight should list \(ids.aPlace) for \"\(ids.aPlaceQuery)\"") {
			try await places.spotlightQuery(ids.aPlaceQuery).contains { Self.name(of: $0) == ids.aPlace }
		}
	}

	/// A place's `name` property, or nil for an entity without one.
	private static func name(of entity: AnyAppEntity) -> String? {
		do {
			let name: String = try entity.name
			return name
		} catch {
			return nil
		}
	}

	// MARK: Waiting

	private struct NothingMatched: Error {
		let name: String
	}

	private struct NeverFinished: Error, CustomStringConvertible {
		let description: String
	}

	private final class Outcome<Value> {
		var result: Result<Value, Error>?
	}

	/// Runs `body` to its end, or throws when it has not ended in `timeout`. A
	/// test method here has to be synchronous (see
	/// `UITestCaseUnbooted.setUpWithError`), so this spins the run loop.
	@discardableResult
	private func finish<Value>(
		_ what: String, timeout: TimeInterval = 45, _ body: @escaping () async throws -> Value
	) throws -> Value {
		let outcome = Outcome<Value>()
		Task { @MainActor in
			do {
				outcome.result = .success(try await body())
			} catch {
				outcome.result = .failure(error)
			}
		}
		_ = waitUntil("Waiting \(timeout)s: \(what)", timeout: timeout) { outcome.result != nil }
		guard let result = outcome.result else {
			throw NeverFinished(description: "\(what) did not finish in \(timeout)s")
		}
		return try result.get()
	}

	/// Asks `condition` until it holds, and fails with its last answer when it
	/// never does. What the app hands iOS arrives a moment after launch. Each
	/// ask gets its own, shorter wait: a Spotlight query made while the index
	/// was being written has been seen never to return.
	private func eventually(_ what: String, timeout: TimeInterval = 60, _ condition: @escaping () async throws -> Bool) {
		var last = "the answer was no"
		let held = waitUntil("Waiting \(timeout)s: \(what)", timeout: timeout) {
			do {
				return try self.finish(what, timeout: 10, condition)
			} catch {
				last = "\(error.localizedDescription) (\(error))"
				return false
			}
		}
		XCTAssertTrue(held, "\(what): \(last)")
	}

	// MARK: The app

	/// The bundle identifier of the app under test, which differs by variant.
	/// Read from the built app, which xcodebuild names to the runner and a
	/// simulator process can read.
	private static func appBundleIdentifier() throws -> String {
		let products = try XCTUnwrap(
			ProcessInfo.processInfo.environment["__XCODE_BUILT_PRODUCTS_DIR_PATHS"]?
				.split(separator: ":").first.map(String.init),
			"xcodebuild should name its build products to the runner")
		let apps = try FileManager.default.contentsOfDirectory(atPath: products)
			.filter { $0.hasSuffix(".app") && !$0.hasSuffix("-Runner.app") }
		let identifiers = apps.compactMap { app in
			NSDictionary(contentsOfFile: "\(products)/\(app)/Info.plist")?["CFBundleIdentifier"] as? String
		}
		return try XCTUnwrap(identifiers.first, "The build products should hold the app under test")
	}
}
